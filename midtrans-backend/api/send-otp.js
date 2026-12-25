const crypto = require('crypto');
const nodemailer = require('nodemailer');
const { renderEmailTemplate } = require('../lib/email-templates');
const { hasFirestore } = require('../lib/firebase');
const { consume, clientIp } = require('../lib/rate-limit');

const OTP_TTL_MS = 10 * 60 * 1000; // 10 menit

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

  const gmailUser = (process.env.GMAIL_USER || '').trim();
  const gmailPass = (process.env.GMAIL_APP_PASSWORD || '').trim();
  const secret = getOtpSecret();

  if (!gmailUser || !gmailPass) {
    return res.status(500).json({
      error:
        'GMAIL_USER atau GMAIL_APP_PASSWORD belum diatur di Environment Variables Vercel.',
    });
  }

  if (!secret) {
    return res.status(500).json({
      error: 'OTP_SECRET belum diatur di Environment Variables Vercel.',
    });
  }

  try {
    const { email, name = 'Pelanggan' } = req.body || {};
    const cleanEmail = String(email || '').trim().toLowerCase();
    const cleanName = String(name || 'Pelanggan').trim();

    if (!cleanEmail || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)) {
      return res.status(400).json({ error: 'Alamat email tidak valid.' });
    }

    if (hasFirestore()) {
      const allowed =
        (await consume('otpSendIp', clientIp(req))) &&
        (await consume('otpSend', `signup|${cleanEmail}`));
      if (!allowed) {
        return res.status(429).json({
          error: 'Terlalu banyak permintaan kode OTP. Coba lagi dalam satu jam.',
        });
      }
    }

    const otp = crypto.randomInt(100000, 1000000).toString();
    const expiresAt = Date.now() + OTP_TTL_MS;
    const signature = createOtpSignature(cleanEmail, otp, expiresAt, secret);
    const otpToken = `${expiresAt}.${signature}`;

    const rendered = renderEmailTemplate('SP032', {
      name: cleanName,
      email: cleanEmail,
      otp,
    });

    const transporter = nodemailer.createTransport({
      service: 'gmail',
      auth: {
        user: gmailUser,
        pass: gmailPass,
      },
    });

    await transporter.sendMail({
      from: `"DigiStore" <${gmailUser}>`,
      to: cleanEmail,
      subject: rendered.subject,
      text: rendered.text,
      html: rendered.html,
    });

    return res.status(200).json({
      ok: true,
      otpToken,
      expiresInSeconds: OTP_TTL_MS / 1000,
    });
  } catch (err) {
    console.error('send-otp error:', err);
    return res.status(500).json({
      error: 'Gagal mengirim email OTP. Periksa konfigurasi Gmail App Password.',
    });
  }
};
