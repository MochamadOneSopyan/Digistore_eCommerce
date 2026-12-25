module.exports = async function handler(req, res) {
  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  if (req.method !== 'GET') {
    return res.status(405).json({ error: 'Method not allowed. Gunakan GET.' });
  }

  const serverKey = (process.env.MIDTRANS_SERVER_KEY || '').trim();
  const isProduction = (process.env.MIDTRANS_IS_PRODUCTION || 'false').toLowerCase() === 'true';

  if (!serverKey) {
    return res.status(500).json({ error: 'MIDTRANS_SERVER_KEY belum diatur di Environment Variables Vercel.' });
  }

  const orderId = (req.query.orderId || '').toString().trim();
  if (!orderId) {
    return res.status(400).json({ error: 'Query parameter orderId wajib diisi.' });
  }

  try {
    const statusUrl = isProduction
      ? `https://api.midtrans.com/v2/${encodeURIComponent(orderId)}/status`
      : `https://api.sandbox.midtrans.com/v2/${encodeURIComponent(orderId)}/status`;

    const authHeader = 'Basic ' + Buffer.from(`${serverKey}:`).toString('base64');

    const response = await fetch(statusUrl, {
      method: 'GET',
      headers: {
        Accept: 'application/json',
        Authorization: authHeader,
      },
    });

    if (response.status === 404) {
      return res.status(200).json({
        order_id: orderId,
        transaction_status: 'pending',
        status_message: 'Menunggu pemilihan metode pembayaran.',
      });
    }

    const data = await response.json();
    if (!response.ok) {
      return res.status(response.status).json(data);
    }

    return res.status(200).json({
      order_id: data.order_id || orderId,
      transaction_status: data.transaction_status || 'pending',
      payment_type: data.payment_type || null,
      fraud_status: data.fraud_status || null,
      status_message: data.status_message || null,
    });
  } catch (err) {
    console.error('status error:', err);
    return res.status(500).json({ error: 'Gagal mengecek status transaksi Midtrans.' });
  }
};
