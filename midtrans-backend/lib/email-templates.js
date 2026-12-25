function formatRupiah(amount) {
  const num = Math.round(Number(amount || 0));
  return 'Rp ' + num.toString().replace(/\B(?=(\d{3})+(?!\d))/g, '.');
}

function escapeHtml(value) {
  return String(value ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function wrapLayout({ badge, badgeColor = '#0057FF', title, bodyHtml, footerNote }) {
  return `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background: #f4f6f9; padding: 24px 12px; color: #111827;">
      <div style="max-width: 520px; margin: 0 auto; background: #ffffff; border: 1px solid #e5e7eb; border-radius: 14px; overflow: hidden;">
        <div style="background: #111827; padding: 18px 24px; color: #ffffff;">
          <div style="font-size: 18px; font-weight: 800; letter-spacing: -0.3px;">DigiStore</div>
          <div style="font-size: 11px; color: #9ca3af; margin-top: 2px;">Official Digital Gadget Store</div>
        </div>
        <div style="padding: 24px;">
          ${badge ? `<div style="display: inline-block; background: ${badgeColor}18; color: ${badgeColor}; font-size: 11px; font-weight: 700; padding: 4px 10px; border-radius: 999px; margin-bottom: 12px;">${escapeHtml(badge)}</div>` : ''}
          <h2 style="margin: 0 0 12px; font-size: 20px; font-weight: 800; color: #111827;">${escapeHtml(title)}</h2>
          ${bodyHtml}
          <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 22px 0 14px;" />
          <p style="margin: 0; font-size: 12px; color: #6b7280; line-height: 1.5;">
            ${escapeHtml(footerNote || 'Email ini dikirim secara otomatis oleh sistem DigiStore. Mohon tidak membalas email ini.')}
          </p>
        </div>
      </div>
    </div>
  `;
}

function renderSummaryRows(rows) {
  const valid = rows.filter(([, v]) => v !== undefined && v !== null && String(v).trim() !== '');
  if (!valid.length) return '';
  return `
    <table style="width: 100%; border-collapse: collapse; margin: 16px 0; background: #f9fafb; border: 1px solid #e5e7eb; border-radius: 10px; overflow: hidden;">
      ${valid
        .map(
          ([label, value]) => `
        <tr>
          <td style="padding: 9px 12px; font-size: 12px; color: #6b7280; border-bottom: 1px solid #e5e7eb;">${escapeHtml(label)}</td>
          <td style="padding: 9px 12px; font-size: 13px; font-weight: 700; color: #111827; text-align: right; border-bottom: 1px solid #e5e7eb;">${escapeHtml(value)}</td>
        </tr>`
        )
        .join('')}
    </table>
  `;
}

function renderButton(label, url) {
  if (!url) return '';
  return `
    <div style="margin: 18px 0 6px; text-align: center;">
      <a href="${escapeHtml(url)}" style="display: inline-block; background: #0057FF; color: #ffffff; text-decoration: none; font-size: 14px; font-weight: 700; padding: 12px 22px; border-radius: 10px;">
        ${escapeHtml(label)}
      </a>
    </div>
  `;
}

/**
 * Mengembalikan { subject, text, html } untuk semua kode template email DigiStore.
 */
function renderEmailTemplate(templateCode, data = {}) {
  const code = String(templateCode || '').trim().toUpperCase();
  const name = data.customerName || data.name || 'Pelanggan DigiStore';
  const orderNumber = data.orderNumber || data.orderId || '-';
  const totalAmount = data.totalAmount != null ? formatRupiah(data.totalAmount) : '';
  const paymentUrl = data.paymentUrl || '';
  const trackingNumber = data.trackingNumber || '';
  const shippingMethod = data.shippingMethod || '';
  const shippingAddress = data.shippingAddress || '';
  const paymentMethod = data.paymentMethod || '';
  const vaNumber = data.vaNumber || '';
  const bank = data.bank || '';
  const cancelReason = data.cancelReason || 'Pesanan dibatalkan.';
  const deadline = data.deadline || '24 jam setelah pesanan dibuat';
  const trackUrl = data.trackUrl || '';
  const otp = data.otp || '';

  switch (code) {
    // ── TRANSACTIONAL ─────────────────────────────────────────────
    case 'SP019':
      return {
        subject: `[DigiStore] Menunggu Pembayaran – ${orderNumber}`,
        text: `Halo ${name},\n\nPesanan ${orderNumber} berhasil dibuat dengan total ${totalAmount}. Silakan selesaikan pembayaran sebelum ${deadline}.\n${paymentUrl ? `Link pembayaran: ${paymentUrl}\n` : ''}\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP019 • Menunggu Pembayaran',
          badgeColor: '#F04438',
          title: 'Selesaikan Pembayaran Anda',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, terima kasih telah berbelanja di DigiStore. Pesanan Anda telah kami terima dan menunggu pembayaran.
            </p>
            ${renderSummaryRows([
              ['Nomor Pesanan', orderNumber],
              ['Total Tagihan', totalAmount],
              ['Kurir', shippingMethod],
              ['Batas Pembayaran', deadline],
            ])}
            ${renderButton('Bayar Sekarang', paymentUrl)}
          `,
        }),
      };

    case 'SP020':
      return {
        subject: `[DigiStore] Pembayaran Berhasil – ${orderNumber}`,
        text: `Halo ${name},\n\nPembayaran untuk pesanan ${orderNumber} sebesar ${totalAmount} telah berhasil diverifikasi. Pesanan Anda sedang kami proses.\n\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP020 • Pembayaran Berhasil',
          badgeColor: '#067647',
          title: 'Pembayaran Telah Diterima',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, pembayaran Anda telah kami verifikasi. Tim gudang kami segera menyiapkan dan mengemas pesanan Anda.
            </p>
            ${renderSummaryRows([
              ['Nomor Pesanan', orderNumber],
              ['Total Dibayar', totalAmount],
              ['Metode Pembayaran', paymentMethod ? paymentMethod.toUpperCase() : 'Midtrans'],
              ['Kurir', shippingMethod],
            ])}
          `,
        }),
      };

    case 'SP021':
      return {
        subject: `[DigiStore] Pesanan Dikirim – ${orderNumber}`,
        text: `Halo ${name},\n\nPesanan ${orderNumber} telah diserahkan ke kurir ${shippingMethod}.\nNomor Resi: ${trackingNumber || '-'}\nAlamat: ${shippingAddress}\n\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP021 • Pesanan Dikirim',
          badgeColor: '#7A5AF8',
          title: 'Paket Anda Sedang dalam Perjalanan',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, kabar baik! Pesanan Anda telah diserahkan ke pihak ekspedisi dan sedang menuju alamat tujuan.
            </p>
            ${renderSummaryRows([
              ['Nomor Pesanan', orderNumber],
              ['Kurir Pengiriman', shippingMethod],
              ['Nomor Resi', trackingNumber || '-'],
              ['Alamat Tujuan', shippingAddress],
            ])}
          `,
        }),
      };

    case 'SP030':
      return {
        subject: `[DigiStore] Pesanan Selesai – ${orderNumber}`,
        text: `Halo ${name},\n\nPesanan ${orderNumber} telah selesai. Terima kasih telah berbelanja di DigiStore!\n\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP030 • Pesanan Selesai',
          badgeColor: '#067647',
          title: 'Terima Kasih Telah Berbelanja!',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, pesanan Anda telah diterima dan dinyatakan selesai. Semoga perangkat baru Anda bermanfaat!
            </p>
            ${renderSummaryRows([
              ['Nomor Pesanan', orderNumber],
              ['Total Transaksi', totalAmount],
              ['Kurir', shippingMethod],
              ['Nomor Resi', trackingNumber || '-'],
            ])}
          `,
        }),
      };

    case 'SP031':
      return {
        subject: `[DigiStore] Pesanan Dibatalkan – ${orderNumber}`,
        text: `Halo ${name},\n\nPesanan ${orderNumber} telah dibatalkan.\nAlasan: ${cancelReason}\nStok produk telah dikembalikan.\n\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP031 • Pesanan Dibatalkan',
          badgeColor: '#DC2626',
          title: 'Pesanan Anda Dibatalkan',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, pesanan berikut telah dibatalkan dan stok produk telah dikembalikan otomatis.
            </p>
            ${renderSummaryRows([
              ['Nomor Pesanan', orderNumber],
              ['Total Pesanan', totalAmount],
              ['Alasan Pembatalan', cancelReason],
            ])}
            <p style="margin: 12px 0 0; font-size: 13px; color: #6b7280;">
              Anda dapat melakukan pemesanan ulang kapan saja melalui aplikasi DigiStore.
            </p>
          `,
        }),
      };

    case 'SP034':
      return {
        subject: `[DigiStore] Instruksi Virtual Account – ${orderNumber}`,
        text: `Halo ${name},\n\nSilakan lakukan pembayaran Virtual Account untuk pesanan ${orderNumber}.\nBank/Metode: ${bank || paymentMethod || 'Virtual Account'}\nNomor VA: ${vaNumber || 'Lihat di halaman pembayaran'}\nTotal: ${totalAmount}\nBatas Waktu: ${deadline}\n${paymentUrl ? `Link pembayaran: ${paymentUrl}\n` : ''}\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP034 • Virtual Account',
          badgeColor: '#0057FF',
          title: 'Instruksi Pembayaran Virtual Account',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, silakan lakukan transfer ke nomor Virtual Account berikut sebelum batas waktu berakhir.
            </p>
            ${renderSummaryRows([
              ['Nomor Pesanan', orderNumber],
              ['Bank / Metode', bank || (paymentMethod ? paymentMethod.toUpperCase() : 'Virtual Account')],
              ['Nomor Virtual Account', vaNumber || 'Tersedia di halaman Midtrans'],
              ['Total Transfer', totalAmount],
              ['Batas Pembayaran', deadline],
            ])}
            ${renderButton('Lihat Detail Pembayaran', paymentUrl)}
          `,
        }),
      };

    // ── NON-TRANSACTIONAL ─────────────────────────────────────────
    case 'SP017':
      return {
        subject: 'Selamat Datang di DigiStore – Pendaftaran Berhasil!',
        text: `Halo ${name},\n\nAkun DigiStore Anda berhasil dibuat dan email telah diverifikasi. Selamat berbelanja perangkat digital resmi!\n\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP017 • Registrasi Berhasil',
          badgeColor: '#067647',
          title: 'Akun Anda Berhasil Dibuat!',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, selamat bergabung di <strong>DigiStore</strong>! Alamat email Anda telah berhasil diverifikasi dan akun siap digunakan untuk berbelanja smartphone, tablet, serta laptop resmi.
            </p>
            ${renderSummaryRows([
              ['Nama Lengkap', name],
              ['Email Terdaftar', data.email || '-'],
              ['Status Akun', 'Aktif & Terverifikasi'],
            ])}
          `,
        }),
      };

    case 'SP026':
      if (data.changed) {
        return {
          subject: '[DigiStore] Kata Sandi Berhasil Diubah',
          text: `Halo ${name},\n\nKata sandi akun DigiStore Anda baru saja berhasil diubah.\n\nJika Anda tidak melakukan perubahan ini, segera hubungi tim dukungan DigiStore.\n\nSalam,\nTim DigiStore`,
          html: wrapLayout({
            badge: 'SP026 • Keamanan Akun',
            badgeColor: '#067647',
            title: 'Kata Sandi Berhasil Diubah',
            bodyHtml: `
              <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
                Halo <strong>${escapeHtml(name)}</strong>, kata sandi akun DigiStore Anda baru saja diperbarui. Anda sekarang dapat masuk menggunakan kata sandi baru.
              </p>
              <p style="margin: 0; font-size: 13px; color: #6b7280;">
                Jika Anda tidak merasa melakukan perubahan ini, segera hubungi tim dukungan DigiStore.
              </p>
            `,
          }),
        };
      }
      if (otp) {
        return {
          subject: `Kode OTP Reset Password DigiStore: ${otp}`,
          text: `Halo ${name},\n\nKode OTP untuk mengatur ulang kata sandi akun DigiStore Anda adalah: ${otp}\n\nKode ini berlaku selama 10 menit. Jangan bagikan kode ini kepada siapa pun.\n\nSalam,\nTim DigiStore`,
          html: wrapLayout({
            badge: 'SP026 • Reset Password OTP',
            badgeColor: '#F59E0B',
            title: 'Atur Ulang Kata Sandi',
            bodyHtml: `
              <p style="margin: 0 0 16px; color: #4b5563; font-size: 14px; line-height: 1.6;">
                Halo <strong>${escapeHtml(name)}</strong>, gunakan kode OTP berikut untuk membuat kata sandi baru di aplikasi DigiStore:
              </p>
              <div style="background: #fff7ed; border: 1px solid #fed7aa; border-radius: 10px; padding: 18px; text-align: center; margin: 16px 0;">
                <span style="font-size: 32px; font-weight: 800; letter-spacing: 8px; color: #111827;">${escapeHtml(otp)}</span>
              </div>
              <p style="margin: 0; color: #6b7280; font-size: 13px;">
                Kode berlaku selama <strong>10 menit</strong>. Abaikan email ini jika Anda tidak merasa meminta reset password.
              </p>
            `,
          }),
        };
      }
      return {
        subject: '[DigiStore] Permintaan Reset Password',
        text: `Halo ${name},\n\nKami menerima permintaan untuk mereset kata sandi akun DigiStore Anda. Silakan cek email tautan reset password dari Firebase untuk membuat kata sandi baru.\n\nAbaikan email ini jika Anda tidak meminta reset password.\n\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP026 • Keamanan Akun',
          badgeColor: '#F59E0B',
          title: 'Permintaan Reset Kata Sandi',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, kami menerima permintaan untuk mengatur ulang kata sandi akun DigiStore Anda.
            </p>
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Silakan buka tautan reset password yang telah dikirimkan ke kotak masuk email Anda (cek juga folder Spam/Promosi).
            </p>
            <p style="margin: 0; font-size: 13px; color: #6b7280;">
              Jika Anda tidak merasa melakukan permintaan ini, abaikan email ini. Akun Anda tetap aman.
            </p>
          `,
        }),
      };

    case 'SP032':
      return {
        subject: `Kode OTP Verifikasi DigiStore: ${otp}`,
        text: `Halo ${name},\n\nKode OTP verifikasi akun DigiStore Anda adalah: ${otp}\n\nKode ini berlaku selama 10 menit. Jangan bagikan kode ini kepada siapa pun.\n\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP032 • Verifikasi OTP',
          badgeColor: '#0057FF',
          title: 'Verifikasi Email DigiStore',
          bodyHtml: `
            <p style="margin: 0 0 16px; color: #4b5563; font-size: 14px; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, gunakan kode OTP berikut untuk menyelesaikan pendaftaran akun Anda:
            </p>
            <div style="background: #f3f4f6; border-radius: 10px; padding: 18px; text-align: center; margin: 16px 0;">
              <span style="font-size: 32px; font-weight: 800; letter-spacing: 8px; color: #111827;">${escapeHtml(otp)}</span>
            </div>
            <p style="margin: 0; color: #6b7280; font-size: 13px;">
              Kode berlaku selama <strong>10 menit</strong>. Abaikan email ini jika Anda tidak merasa mendaftar di DigiStore.
            </p>
          `,
        }),
      };

    case 'SP036':
      return {
        subject: `[DigiStore Guest] Menunggu Pembayaran – ${orderNumber}`,
        text: `Halo ${name},\n\nPesanan tamu (guest checkout) ${orderNumber} telah dibuat dengan total ${totalAmount}. Selesaikan pembayaran sebelum ${deadline}.\n${paymentUrl ? `Link pembayaran: ${paymentUrl}\n` : ''}\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP036 • Guest Checkout • Menunggu Pembayaran',
          badgeColor: '#F04438',
          title: 'Selesaikan Pembayaran Pesanan Tamu',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, terima kasih telah melakukan pemesanan sebagai tamu di DigiStore. Simpan nomor pesanan ini untuk melacak paket Anda nanti.
            </p>
            ${renderSummaryRows([
              ['Nomor Pesanan', orderNumber],
              ['Total Tagihan', totalAmount],
              ['Kurir', shippingMethod],
              ['Batas Pembayaran', deadline],
            ])}
            ${renderButton('Bayar Sekarang', paymentUrl)}
          `,
        }),
      };

    case 'SP025':
      return {
        subject: `[DigiStore] Informasi Pelacakan Pesanan – ${orderNumber}`,
        text: `Halo ${name},\n\nBerikut informasi pelacakan pesanan tamu Anda:\nNomor Pesanan: ${orderNumber}\nKurir: ${shippingMethod}\nNomor Resi: ${trackingNumber || '-'}\n${trackUrl ? `Link pelacakan: ${trackUrl}\n` : ''}\nSalam,\nTim DigiStore`,
        html: wrapLayout({
          badge: 'SP025 • Lacak Pesanan Tamu',
          badgeColor: '#0057FF',
          title: 'Lacak Pesanan Anda',
          bodyHtml: `
            <p style="margin: 0 0 12px; font-size: 14px; color: #374151; line-height: 1.6;">
              Halo <strong>${escapeHtml(name)}</strong>, gunakan detail berikut untuk memantau posisi terkini pesanan guest checkout Anda.
            </p>
            ${renderSummaryRows([
              ['Nomor Pesanan', orderNumber],
              ['Kurir', shippingMethod],
              ['Nomor Resi', trackingNumber || '-'],
              ['Status Terakhir', data.status || 'Diproses'],
            ])}
            ${renderButton('Lacak Pesanan', trackUrl)}
          `,
        }),
      };

    default:
      return null;
  }
}

module.exports = { renderEmailTemplate };
