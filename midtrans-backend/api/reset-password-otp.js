const crypto = require('crypto');
const { renderEmailTemplate } = require('../lib/email-templates');
const { getAdmin, hasFirestore } = require('../lib/firebase');
const { mailConfig, sendMail } = require('../lib/mailer');
const { consume, markUsedOnce } = require('../lib/rate-limit');

function getOtpSecret() {
  return (
    process.env.OTP_SECRET ||
    process.env.GMAIL_APP_PASSWORD ||
    ''
  ).trim();
}

function createResetOtpSignature(email, otp, expiresAt, secret) {
  return crypto
    .createHmac('sha256', secret)
    .update(`reset-password|${email.toLowerCase()}|${otp}|${expiresAt}`)
    .digest('hex');
}

async function sendPasswordChangedEmail(email, name) {
  if (!mailConfig()) return;

  try {
    const rendered = renderEmailTemplate('SP026', {
      name: name || 'Pelanggan DigiStore',
      email,
      changed: true,
    });
    await sendMail(email, rendered);
  } catch (err) {
    console.error('password-changed email error:', err);
  }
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
    const { email, otp, otpToken, newPassword } = req.body || {};
    const cleanEmail = String(email || '').trim().toLowerCase();
    const cleanOtp = String(otp || '').trim();
    const cleanToken = String(otpToken || '').trim();
    const cleanPassword = String(newPassword || '');

    if (!cleanEmail || !cleanOtp || !cleanToken || !cleanPassword) {
      return res.status(400).json({
        error: 'Email, kode OTP, token, dan kata sandi baru wajib diisi.',
      });
    }

    if (!/^\d{6}$/.test(cleanOtp)) {
      return res.status(400).json({
        error: 'Kode OTP harus berupa 6 digit angka.',
      });
    }

    if (cleanPassword.length < 6) {
      return res.status(400).json({
        error: 'Kata sandi baru minimal 6 karakter.',
      });
    }

    const parts = cleanToken.split('.');
    if (parts.length !== 2) {
      return res.status(400).json({
        error: 'Token OTP tidak valid. Silakan minta kode baru.',
      });
    }

    const expiresAt = Number(parts[0]);
    const providedSig = parts[1];

    if (!Number.isFinite(expiresAt) || Date.now() > expiresAt) {
      return res.status(400).json({
        error: 'Kode OTP sudah kedaluwarsa. Silakan kirim ulang kode.',
      });
    }

    // Tanpa Firestore percobaan tidak bisa dibatasi, jadi reset ditolak.
    if (!hasFirestore()) {
      return res.status(500).json({
        error: 'FIREBASE_SERVICE_ACCOUNT belum diatur di Environment Variables Vercel.',
      });
    }
    if (!(await consume('otpVerify', `reset|${cleanEmail}`))) {
      return res.status(429).json({
        error: 'Terlalu banyak percobaan. Coba lagi dalam 15 menit.',
      });
    }

    const expectedSig = createResetOtpSignature(cleanEmail, cleanOtp, expiresAt, secret);
    const a = Buffer.from(providedSig, 'hex');
    const b = Buffer.from(expectedSig, 'hex');

    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
      return res.status(400).json({
        error: 'Kode OTP salah. Silakan periksa kembali email Anda.',
      });
    }

    // Perbarui password pengguna di Firebase Auth menggunakan Firebase Admin SDK
    const auth = getAdmin().auth();
    const userRecord = await auth.getUserByEmail(cleanEmail);
    if (!(await markUsedOnce(cleanToken))) {
      return res.status(400).json({
        error: 'Kode OTP sudah dipakai. Silakan minta kode baru.',
      });
    }
    await auth.updateUser(userRecord.uid, {
      password: cleanPassword,
    });

    await sendPasswordChangedEmail(cleanEmail, userRecord.displayName);

    return res.status(200).json({
      ok: true,
      message: 'Kata sandi berhasil diperbarui. Silakan masuk dengan kata sandi baru.',
    });
  } catch (err) {
    console.error('reset-password-otp error:', err);
    if (err && err.code === 'auth/user-not-found') {
      return res.status(404).json({
        error: 'Akun dengan email tersebut tidak ditemukan.',
      });
    }
    return res.status(500).json({
      error: 'Gagal mengatur ulang kata sandi.',
    });
  }
};
