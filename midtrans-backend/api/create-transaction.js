module.exports = async function handler(req, res) {
  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed. Gunakan POST.' });
  }

  const serverKey = (process.env.MIDTRANS_SERVER_KEY || '').trim();
  const isProduction = (process.env.MIDTRANS_IS_PRODUCTION || 'false').toLowerCase() === 'true';

  if (!serverKey) {
    return res.status(500).json({ error: 'MIDTRANS_SERVER_KEY belum diatur di Environment Variables Vercel.' });
  }

  try {
    const {
      orderId,
      grossAmount,
      items = [],
      shippingCost = 0,
      shippingMethod = 'Pengiriman',
      customerName = 'Pelanggan DigiStore',
      customerEmail = 'customer@digistore.app',
      customerAddress = '',
    } = req.body || {};

    if (!orderId || !grossAmount) {
      return res.status(400).json({ error: 'orderId dan grossAmount wajib diisi.' });
    }

    const itemDetails = [
      ...items.map((item) => ({
        id: String(item.id || item.productId || 'ITEM'),
        price: Math.round(Number(item.price)),
        quantity: Math.round(Number(item.quantity || 1)),
        name: String(item.name || item.productName || 'Produk DigiStore').slice(0, 50),
      })),
    ];

    if (Number(shippingCost) > 0) {
      itemDetails.push({
        id: 'SHIPPING',
        price: Math.round(Number(shippingCost)),
        quantity: 1,
        name: String(shippingMethod).slice(0, 50),
      });
    }

    const payload = {
      transaction_details: {
        order_id: String(orderId),
        gross_amount: Math.round(Number(grossAmount)),
      },
      ...(itemDetails.length > 0 ? { item_details: itemDetails } : {}),
      customer_details: {
        first_name: customerName || 'Pelanggan DigiStore',
        email: customerEmail || 'customer@digistore.app',
        shipping_address: {
          first_name: customerName || 'Pelanggan DigiStore',
          address: customerAddress || '',
        },
      },
      callbacks: {
        finish: 'https://digistore.app/payment/finish',
      },
    };

    const snapUrl = isProduction
      ? 'https://app.midtrans.com/snap/v1/transactions'
      : 'https://app.sandbox.midtrans.com/snap/v1/transactions';

    const authHeader = 'Basic ' + Buffer.from(`${serverKey}:`).toString('base64');

    const response = await fetch(snapUrl, {
      method: 'POST',
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
        Authorization: authHeader,
      },
      body: JSON.stringify(payload),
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
    console.error('create-transaction error:', err);
    return res.status(500).json({ error: 'Gagal membuat transaksi Midtrans.' });
  }
};
