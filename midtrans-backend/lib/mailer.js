const nodemailer = require('nodemailer');

function mailConfig() {
  const user = (process.env.GMAIL_USER || '').trim();
  const pass = (process.env.GMAIL_APP_PASSWORD || '').trim();
  return user && pass ? { user, pass } : null;
}

async function sendMail(to, rendered) {
  const auth = mailConfig();
  if (!auth) throw new Error('GMAIL_USER atau GMAIL_APP_PASSWORD belum diatur.');
  await nodemailer.createTransport({ service: 'gmail', auth }).sendMail({
    from: `"DigiStore" <${auth.user}>`,
    to,
    subject: rendered.subject,
    text: rendered.text,
    html: rendered.html,
  });
}

module.exports = { mailConfig, sendMail };
