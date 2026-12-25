const crypto = require('crypto');
const { hasFirestore } = require('../lib/firebase');
const { consume } = require('../lib/rate-limit');

function getOtpSecret() {
  return (
    process.env.OTP_SECRET ||
    process.env.GMAIL_APP_PASSWORD ||
    ''
  ).trim();
}

function createOtpSignature(email, otp, expiresAt, secret) {
  return crypto
    .createHmac('sha256', secret)
    .update(`${email.toLowerCase()}|${otp}|${expiresAt}`)
    .digest('hex');
}

module.exports = async function handler(req, res) {
  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed. Gunakan POST.' });
  }

  const secret = getOtpSecret();
  if (!secret) {
    return res.status(500).json({ error: 'OTP_SECRET belum diatur.' });
  }

  try {
    const { email, otp, otpToken } = req.body || {};
    const cleanEmail = String(email || '').trim().toLowerCase();
    const cleanOtp = String(otp || '').trim();
    const cleanToken = String(otpToken || '').trim();

    if (!cleanEmail || !cleanOtp || !cleanToken) {
      return res.status(400).json({
        verified: false,
        error: 'Email, kode OTP, dan token wajib diisi.',
      });
    }

    if (!/^\d{6}$/.test(cleanOtp)) {
      return res.status(400).json({
        verified: false,
        error: 'Kode OTP harus berupa 6 digit angka.',
      });
    }

    const parts = cleanToken.split('.');
    if (parts.length !== 2) {
      return res.status(400).json({
        verified: false,
        error: 'Token OTP tidak valid. Silakan minta kode baru.',
      });
    }

    const expiresAt = Number(parts[0]);
    const providedSig = parts[1];

    if (!Number.isFinite(expiresAt) || Date.now() > expiresAt) {
      return res.status(400).json({
        verified: false,
        error: 'Kode OTP sudah kedaluwarsa. Silakan kirim ulang kode.',
      });
    }

    if (hasFirestore() && !(await consume('otpVerify', `signup|${cleanEmail}`))) {
      return res.status(429).json({
        verified: false,
        error: 'Terlalu banyak percobaan. Coba lagi dalam 15 menit.',
      });
    }

    const expectedSig = createOtpSignature(cleanEmail, cleanOtp, expiresAt, secret);
    const a = Buffer.from(providedSig, 'hex');
    const b = Buffer.from(expectedSig, 'hex');

    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
      return res.status(400).json({
        verified: false,
        error: 'Kode OTP salah. Silakan periksa kembali email Anda.',
      });
    }

    return res.status(200).json({
      verified: true,
      message: 'Email berhasil diverifikasi.',
    });
  } catch (err) {
    console.error('verify-otp error:', err);
    return res.status(500).json({
      verified: false,
      error: 'Gagal memverifikasi kode OTP.',
    });
  }
};
