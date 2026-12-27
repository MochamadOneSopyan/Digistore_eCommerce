const { getAdmin, hasFirestore } = require('../lib/firebase');
const { findOrder, WAITING } = require('../lib/orders');
const { unitPrice, shippingCost, pointsDiscount } = require('../lib/pricing');
const midtrans = require('../lib/midtrans');

class OrderError extends Error {}

const PAYMENT_MINUTES = 24 * 60;

/** Sisa waktu bayar dalam menit, dihitung sejak pesanan dibuat. */
function minutesLeft(createdAt) {
  if (!createdAt?.toMillis) return PAYMENT_MINUTES;
  const elapsed = Math.floor((Date.now() - createdAt.toMillis()) / 60000);
  return Math.min(PAYMENT_MINUTES, PAYMENT_MINUTES - elapsed);
}

/** Menghitung ulang tagihan dari Firestore; angka dari aplikasi tidak dipercaya. */
async function trustedOrder(orderNumber) {
  const doc = await findOrder(orderNumber);
  if (!doc) throw new OrderError('Pesanan tidak ditemukan.');
  const order = doc.data();
  if (order.status !== WAITING) {
    throw new OrderError('Pesanan ini sudah tidak menunggu pembayaran.');
  }
  const expiryMinutes = minutesLeft(order.createdAt);
  if (expiryMinutes < 1) {
    throw new OrderError('Batas waktu pembayaran sudah berakhir.');
  }

  const items = Array.isArray(order.items) ? order.items : [];
  if (items.length === 0) throw new OrderError('Pesanan tidak memiliki produk.');

  const refs = items.map((i) =>
    getAdmin().firestore().collection('products').doc(String(i.productId || '-'))
  );
  const products = await getAdmin().firestore().getAll(...refs);

  let subtotal = 0;
  items.forEach((item, index) => {
    const quantity = Number(item.quantity);
    if (!products[index].exists || !Number.isInteger(quantity) || quantity <= 0) {
      throw new OrderError(`Produk ${item.productName || ''} tidak valid.`);
    }
    if (unitPrice(products[index].data(), item.variant) !== item.price) {
      throw new OrderError(
        `Harga ${item.productName} sudah berubah. Silakan buat pesanan baru.`
      );
    }
    subtotal += item.price * quantity;
  });

  const expectedShipping = shippingCost(order.courierCode, order.latitude, order.longitude);
  const discount = pointsDiscount(order);
  // Toleransi satu langkah pembulatan antara Dart dan JavaScript.
  if (
    expectedShipping === null ||
    discount === null ||
    Math.abs(expectedShipping - order.shippingCost) > 1000 ||
    subtotal + order.shippingCost - discount !== order.totalAmount
  ) {
    throw new OrderError('Total pesanan tidak sesuai. Silakan buat pesanan baru.');
  }

  return {
    orderId: orderNumber,
    grossAmount: order.totalAmount,
    items,
    shippingCost: order.shippingCost,
    pointsDiscount: discount,
    shippingMethod: order.shippingMethod,
    customerName: order.customerName,
    customerEmail: order.customerEmail,
    customerAddress: order.shippingAddress,
    expiryMinutes,
  };
}

/** Waktu dalam format Midtrans, zona WIB. */
function jakartaTime(date) {
  const shifted = new Date(date.getTime() + 7 * 60 * 60 * 1000);
  return `${shifted.toISOString().slice(0, 19).replace('T', ' ')} +0700`;
}

module.exports = async function handler(req, res) {
  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed. Gunakan POST.' });
  }

  if (!midtrans.serverKey()) {
    return res.status(500).json({ error: 'MIDTRANS_SERVER_KEY belum diatur di Environment Variables Vercel.' });
  }

  try {
    const body = req.body || {};
    if (!body.orderId || !body.grossAmount) {
      return res.status(400).json({ error: 'orderId dan grossAmount wajib diisi.' });
    }

    let order = body;
    if (hasFirestore()) {
      order = await trustedOrder(String(body.orderId));
    } else if (midtrans.isProduction()) {
      return res.status(500).json({ error: 'FIREBASE_SERVICE_ACCOUNT wajib diatur untuk mode produksi.' });
    } else {
      console.warn('FIREBASE_SERVICE_ACCOUNT belum diatur: nominal tidak diverifikasi.');
    }

    const itemDetails = (order.items || []).map((item) => ({
      id: String(item.id || item.productId || 'ITEM'),
      price: Math.round(Number(item.price)),
      quantity: Math.round(Number(item.quantity || 1)),
      name: String(item.name || item.productName || 'Produk DigiStore').slice(0, 50),
    }));

    if (Number(order.shippingCost) > 0) {
      itemDetails.push({
        id: 'SHIPPING',
        price: Math.round(Number(order.shippingCost)),
        quantity: 1,
        name: String(order.shippingMethod || 'Pengiriman').slice(0, 50),
      });
    }

    // Jumlah rincian harus sama dengan total, jadi potongan ditulis negatif.
    if (Number(order.pointsDiscount) > 0) {
      itemDetails.push({
        id: 'POINTS',
        price: -Math.round(Number(order.pointsDiscount)),
        quantity: 1,
        name: 'Potongan Poin Game',
      });
    }

    const customerName = order.customerName || 'Pelanggan DigiStore';
    const response = await midtrans.createSnap({
      transaction_details: {
        order_id: String(order.orderId),
        gross_amount: Math.round(Number(order.grossAmount)),
      },
      ...(itemDetails.length > 0 ? { item_details: itemDetails } : {}),
      customer_details: {
        first_name: customerName,
        email: order.customerEmail || 'customer@digistore.app',
        shipping_address: {
          first_name: customerName,
          address: order.customerAddress || '',
        },
      },
      // Sama dengan batas 24 jam di aplikasi, agar pesanan yang sudah
      // dibatalkan tidak bisa dibayar lagi.
      expiry: {
        start_time: jakartaTime(new Date()),
        unit: 'minute',
        duration: hasFirestore() ? order.expiryMinutes : PAYMENT_MINUTES,
      },
      callbacks: {
        finish: 'https://digistore.app/payment/finish',
      },
    });

    const data = await response.json();
    if (!response.ok) {
      return res.status(response.status).json(data);
    }

    return res.status(200).json({
      token: data.token,
      redirect_url: data.redirect_url,
    });
  } catch (err) {
    if (err instanceof OrderError) {
      return res.status(409).json({ error: err.message });
    }
    console.error('create-transaction error:', err);
    return res.status(500).json({ error: 'Gagal membuat transaksi Midtrans.' });
  }
};
