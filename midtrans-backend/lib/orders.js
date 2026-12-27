const { getAdmin } = require('./firebase');
const { mailConfig, sendMail } = require('./mailer');
const { renderEmailTemplate } = require('./email-templates');

const WAITING = 'Menunggu Pembayaran';
const WAREHOUSE = 'Gudang DigiStore Pusat, Jakarta';

async function findOrder(orderNumber) {
  const snap = await getAdmin()
    .firestore()
    .collection('orders')
    .where('orderNumber', '==', orderNumber)
    .limit(2)
    .get();
  if (snap.size > 1) console.error('Nomor pesanan ganda:', orderNumber);
  return snap.size === 1 ? snap.docs[0] : null;
}

function mapStatus(transactionStatus, fraudStatus) {
  if (transactionStatus === 'settlement') return 'Diproses';
  if (transactionStatus === 'capture') {
    return fraudStatus === 'challenge' ? WAITING : 'Diproses';
  }
  if (['deny', 'cancel', 'expire'].includes(transactionStatus)) return 'Dibatalkan';
  return WAITING;
}

/** Mengembalikan stok total dan, bila dilacak, stok warna. */
function restoredStock(product, items, trackVariants) {
  const update = {
    stock: Number(product.stock || 0) + items.reduce((n, i) => n + i.quantity, 0),
  };
  if (trackVariants && Array.isArray(product.colorVariants)) {
    update.colorVariants = product.colorVariants.map((v) => ({
      ...v,
      stock:
        Number(v.stock || 0) +
        items
          .filter((i) => String(i.variant || '').split(' • ')[0] === v.name)
          .reduce((n, i) => n + i.quantity, 0),
    }));
  }
  return update;
}

/**
 * Menerapkan status Midtrans yang sudah terverifikasi ke dokumen pesanan.
 * Hanya pesanan yang masih menunggu pembayaran yang statusnya berubah.
 * Mengembalikan true jika Firestore sudah mencerminkan status Midtrans.
 */
async function syncOrder(midtrans) {
  const doc = await findOrder(midtrans.order_id);
  if (!doc) return false;

  const firestore = getAdmin().firestore();
  const { Timestamp, FieldValue } = getAdmin().firestore;
  const target = mapStatus(midtrans.transaction_status, midtrans.fraud_status);

  const result = await firestore.runTransaction(async (tx) => {
    const snap = await tx.get(doc.ref);
    const order = snap.data();
    if (!order) return { synced: false };

    const paid = target === 'Diproses';
    if (paid && Math.round(Number(midtrans.gross_amount)) !== order.totalAmount) {
      console.error('Nominal pembayaran tidak cocok:', midtrans.order_id);
      tx.update(doc.ref, { paymentMismatch: true });
      return { synced: true };
    }

    if (order.status !== WAITING) {
      if (paid && order.status === 'Dibatalkan') {
        console.error('Pembayaran masuk setelah dibatalkan:', midtrans.order_id);
        tx.update(doc.ref, { paidAfterCancel: true });
      }
      return { synced: true };
    }

    const update = { midtransTransactionStatus: midtrans.transaction_status };
    if (midtrans.payment_type) update.paymentMethod = midtrans.payment_type;
    if (target === WAITING) {
      tx.update(doc.ref, update);
      return { synced: true };
    }

    if (target === 'Dibatalkan' && !order.stockRestored) {
      const byProduct = new Map();
      for (const item of order.items || []) {
        const quantity = Math.trunc(Number(item.quantity) || 0);
        if (!item.productId || quantity <= 0) continue;
        if (!byProduct.has(item.productId)) byProduct.set(item.productId, []);
        byProduct.get(item.productId).push({ variant: item.variant, quantity });
      }
      const refs = [...byProduct.keys()].map((id) =>
        firestore.collection('products').doc(id)
      );
      const products = refs.length > 0 ? await tx.getAll(...refs) : [];
      for (const product of products) {
        if (!product.exists) continue;
        tx.update(
          product.ref,
          restoredStock(
            product.data(),
            byProduct.get(product.id),
            order.variantStockTracked === true
          )
        );
      }
      update.stockRestored = true;

      const pointsUsed = Math.trunc(Number(order.pointsUsed) || 0);
      if (pointsUsed > 0) {
        tx.update(firestore.collection('wallets').doc(order.userId), {
          pointsSpent: FieldValue.increment(-pointsUsed),
          lastOrderId: doc.id,
        });
      }
    }

    update.status = target;
    update.lastLocation = WAREHOUSE;
    update.trackingHistory = FieldValue.arrayUnion({
      title: paid ? 'Pesanan Sedang Dikemas' : 'Pesanan Dibatalkan',
      location: WAREHOUSE,
      description: paid
        ? 'Pembayaran diterima. Paket sedang disiapkan di gudang.'
        : 'Pesanan dibatalkan dan stok produk dikembalikan.',
      timestamp: Timestamp.now(),
    });
    tx.update(doc.ref, update);
    return { synced: true, changed: { ...order, ...update } };
  });

  if (result.changed) await notifyCustomer(result.changed, target);
  return result.synced;
}

async function notifyCustomer(order, status) {
  if (!order.customerEmail || !mailConfig()) return;
  try {
    const rendered = renderEmailTemplate(status === 'Diproses' ? 'SP020' : 'SP031', {
      customerName: order.customerName || 'Pelanggan DigiStore',
      orderNumber: order.orderNumber,
      totalAmount: order.totalAmount,
      paymentMethod: order.paymentMethod,
      shippingMethod: order.shippingMethod,
      cancelReason: 'Pembayaran dibatalkan atau kedaluwarsa.',
    });
    await sendMail(order.customerEmail, rendered);
  } catch (err) {
    console.error('Gagal mengirim email status pesanan:', err);
  }
}

module.exports = { findOrder, syncOrder, WAITING };
