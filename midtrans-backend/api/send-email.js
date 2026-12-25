const nodemailer = require('nodemailer');
const { renderEmailTemplate } = require('../lib/email-templates');

module.exports = async function handler(req, res) {
  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed. Gunakan POST.' });
  }

  const gmailUser = (process.env.GMAIL_USER || '').trim();
  const gmailPass = (process.env.GMAIL_APP_PASSWORD || '').trim();

  if (!gmailUser || !gmailPass) {
    return res.status(500).json({
      error:
        'GMAIL_USER atau GMAIL_APP_PASSWORD belum diatur di Environment Variables Vercel.',
    });
  }

  try {
    const { template, to, data = {} } = req.body || {};
    const recipient = String(to || '').trim().toLowerCase();

    if (!template || !recipient) {
      return res.status(400).json({
        error: 'Field template dan to (email tujuan) wajib diisi.',
      });
    }

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(recipient)) {
      return res.status(400).json({ error: 'Alamat email tujuan tidak valid.' });
    }

    const rendered = renderEmailTemplate(template, { ...data, email: data.email || recipient });
    if (!rendered) {
      return res.status(400).json({
        error: `Template email "${template}" tidak dikenal.`,
      });
    }

    const transporter = nodemailer.createTransport({
      service: 'gmail',
      auth: {
        user: gmailUser,
        pass: gmailPass,
      },
    });

    await transporter.sendMail({
      from: `"DigiStore" <${gmailUser}>`,
      to: recipient,
      subject: rendered.subject,
      text: rendered.text,
      html: rendered.html,
    });

    return res.status(200).json({
      ok: true,
      template: String(template).toUpperCase(),
      to: recipient,
    });
  } catch (err) {
    console.error('send-email error:', err);
    return res.status(500).json({
      error: 'Gagal mengirim email. Periksa konfigurasi Gmail App Password.',
    });
  }
};
