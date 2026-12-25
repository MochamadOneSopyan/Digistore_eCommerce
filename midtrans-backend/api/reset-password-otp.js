const crypto = require('crypto');
const admin = require('firebase-admin');
const nodemailer = require('nodemailer');
const { renderEmailTemplate } = require('../lib/email-templates');

function getOtpSecret() {
  return (
    process.env.OTP_SECRET ||
    process.env.GMAIL_APP_PASSWORD ||
    process.env.MIDTRANS_SERVER_KEY ||
    ''
  ).trim();
}

function createResetOtpSignature(email, otp, expiresAt, secret) {
  return crypto
    .createHmac('sha256', secret)
    .update(`reset-password|${email.toLowerCase()}|${otp}|${expiresAt}`)
    .digest('hex');
}

function initFirebaseAdmin() {
  if (admin.apps.length > 0) return admin.app();

  const raw = (process.env.FIREBASE_SERVICE_ACCOUNT || '').trim();
  if (!raw) {
    throw new Error(
      'FIREBASE_SERVICE_ACCOUNT belum diatur di Environment Variables Vercel.'
    );
  }

  let serviceAccount;
  try {
    serviceAccount = JSON.parse(raw);
  } catch {
    throw new Error('Format JSON FIREBASE_SERVICE_ACCOUNT tidak valid.');
  }

  return admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
}

async function sendPasswordChangedEmail(email, name) {
  const gmailUser = (process.env.GMAIL_USER || '').trim();
  const gmailPass = (process.env.GMAIL_APP_PASSWORD || '').trim();
  if (!gmailUser || !gmailPass) return;

  try {
    const rendered = renderEmailTemplate('SP026', {
      name: name || 'Pelanggan DigiStore',
      email,
      changed: true,
    });
    const transporter = nodemailer.createTransport({
      service: 'gmail',
      auth: { user: gmailUser, pass: gmailPass },
    });
    await transporter.sendMail({
      from: `"DigiStore" <${gmailUser}>`,
      to: email,
      subject: rendered.subject,
      text: rendered.text,
      html: rendered.html,
    });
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

    const expectedSig = createResetOtpSignature(cleanEmail, cleanOtp, expiresAt, secret);
    const a = Buffer.from(providedSig, 'hex');
    const b = Buffer.from(expectedSig, 'hex');

    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
      return res.status(400).json({
        error: 'Kode OTP salah. Silakan periksa kembali email Anda.',
      });
    }

    // Perbarui password pengguna di Firebase Auth menggunakan Firebase Admin SDK
    initFirebaseAdmin();
    const userRecord = await admin.auth().getUserByEmail(cleanEmail);
    await admin.auth().updateUser(userRecord.uid, {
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
      error: err.message || 'Gagal mengatur ulang kata sandi.',
    });
  }
};
