const crypto = require('crypto');
const { hasFirestore } = require('../lib/firebase');
const { syncOrder } = require('../lib/orders');
const midtrans = require('../lib/midtrans');

module.exports = async function handler(req, res) {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed. Gunakan POST.' });
  }

  const serverKey = midtrans.serverKey();
  if (!serverKey) {
    return res.status(500).json({ error: 'MIDTRANS_SERVER_KEY belum diatur.' });
  }

  try {
    const notif = req.body || {};
    const { order_id, status_code, gross_amount, signature_key } = notif;

    if (!order_id || !status_code || !gross_amount || !signature_key) {
      return res.status(400).json({ error: 'Payload notifikasi Midtrans tidak lengkap.' });
    }

    const expected = crypto
      .createHash('sha512')
      .update(`${order_id}${status_code}${gross_amount}${serverKey}`)
      .digest();
    const provided = Buffer.from(String(signature_key), 'hex');
    if (
      provided.length !== expected.length ||
      !crypto.timingSafeEqual(provided, expected)
    ) {
      return res.status(403).json({ error: 'Invalid signature_key.' });
    }

    if (!hasFirestore()) {
      console.warn('Webhook diterima, tetapi FIREBASE_SERVICE_ACCOUNT belum diatur.');
      return res.status(200).json({ ok: true, synced: false });
    }

    // transaction_status tidak ikut ditandatangani, jadi ambil langsung
    // dari Midtrans.
    const { ok, notFound, data } = await midtrans.fetchStatus(String(order_id));
    if (notFound) return res.status(200).json({ ok: true, synced: false });
    if (!ok) throw new Error('Midtrans status API tidak merespons dengan benar.');

    const synced = await syncOrder(data);
    return res.status(200).json({ ok: true, synced });
  } catch (err) {
    // Status 500 membuat Midtrans mengirim ulang notifikasi.
    console.error('webhook error:', err);
    return res.status(500).json({ error: 'Webhook processing failed.' });
  }
};
