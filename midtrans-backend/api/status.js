const { hasFirestore } = require('../lib/firebase');
const { syncOrder } = require('../lib/orders');
const midtrans = require('../lib/midtrans');

module.exports = async function handler(req, res) {
  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  if (req.method !== 'GET') {
    return res.status(405).json({ error: 'Method not allowed. Gunakan GET.' });
  }

  if (!midtrans.serverKey()) {
    return res.status(500).json({ error: 'MIDTRANS_SERVER_KEY belum diatur di Environment Variables Vercel.' });
  }

  const orderId = (req.query.orderId || '').toString().trim();
  if (!orderId) {
    return res.status(400).json({ error: 'Query parameter orderId wajib diisi.' });
  }

  try {
    const { ok, notFound, httpStatus, data } = await midtrans.fetchStatus(orderId);

    if (notFound) {
      return res.status(200).json({
        order_id: orderId,
        transaction_status: 'pending',
        status_message: 'Menunggu pemilihan metode pembayaran.',
      });
    }

    if (!ok) {
      return res.status(httpStatus).json(data);
    }

    // `synced` memberi tahu aplikasi bahwa pesanan sudah diperbarui server.
    let synced = false;
    if (hasFirestore() && data.order_id) {
      try {
        synced = await syncOrder(data);
      } catch (err) {
        console.error('status sync error:', err);
      }
    }

    return res.status(200).json({
      order_id: data.order_id || orderId,
      transaction_status: data.transaction_status || 'pending',
      payment_type: data.payment_type || null,
      fraud_status: data.fraud_status || null,
      status_message: data.status_message || null,
      synced,
    });
  } catch (err) {
    console.error('status error:', err);
    return res.status(500).json({ error: 'Gagal mengecek status transaksi Midtrans.' });
  }
};
