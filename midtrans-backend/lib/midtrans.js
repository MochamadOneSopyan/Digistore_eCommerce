function serverKey() {
  return (process.env.MIDTRANS_SERVER_KEY || '').trim();
}

function isProduction() {
  return (process.env.MIDTRANS_IS_PRODUCTION || 'false').toLowerCase() === 'true';
}

function headers() {
  return {
    Accept: 'application/json',
    'Content-Type': 'application/json',
    Authorization: 'Basic ' + Buffer.from(`${serverKey()}:`).toString('base64'),
  };
}

function createSnap(payload) {
  const host = isProduction() ? 'app.midtrans.com' : 'app.sandbox.midtrans.com';
  return fetch(`https://${host}/snap/v1/transactions`, {
    method: 'POST',
    headers: headers(),
    body: JSON.stringify(payload),
  });
}

/** Status transaksi langsung dari Midtrans. `notFound` bila belum memilih metode. */
async function fetchStatus(orderId) {
  const host = isProduction() ? 'api.midtrans.com' : 'api.sandbox.midtrans.com';
  const response = await fetch(
    `https://${host}/v2/${encodeURIComponent(orderId)}/status`,
    { headers: headers() }
  );
  const data = await response.json().catch(() => ({}));
  const notFound = response.status === 404 || String(data.status_code) === '404';
  return { ok: response.ok && !notFound, notFound, httpStatus: response.status, data };
}

module.exports = { serverKey, isProduction, createSnap, fetchStatus };
