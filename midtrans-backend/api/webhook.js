const crypto = require('crypto');

module.exports = async function handler(req, res) {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed. Gunakan POST.' });
  }

  const serverKey = (process.env.MIDTRANS_SERVER_KEY || '').trim();
  if (!serverKey) {
    return res.status(500).json({ error: 'MIDTRANS_SERVER_KEY belum diatur.' });
  }

  try {
    const notif = req.body || {};
    const { order_id, status_code, gross_amount, signature_key, transaction_status, fraud_status, payment_type } = notif;

    if (!order_id || !status_code || !gross_amount || !signature_key) {
      return res.status(400).json({ error: 'Payload notifikasi Midtrans tidak lengkap.' });
    }

    // Verifikasi signature_key dari Midtrans
    const expectedSignature = crypto
      .createHash('sha512')
      .update(`${order_id}${status_code}${gross_amount}${serverKey}`)
      .digest('hex');

    if (signature_key !== expectedSignature) {
      return res.status(403).json({ error: 'Invalid signature_key.' });
    }

    console.log('Midtrans webhook verified:', {
      order_id,
      transaction_status,
      fraud_status,
      payment_type,
    });

    // Opsional: jika nanti ingin update Firestore otomatis dari webhook,
    // tambahkan firebase-admin dengan FIREBASE_SERVICE_ACCOUNT di env Vercel.

    return res.status(200).json({ ok: true });
  } catch (err) {
    console.error('webhook error:', err);
    return res.status(500).json({ error: 'Webhook processing failed.' });
  }
};
