# DigiStore

Aplikasi belanja smartphone, tablet, dan laptop untuk Android. Dibuat dengan Flutter dan Firebase, dengan pembayaran Midtrans Sandbox dan pemilihan alamat lewat peta.

> Proyek pembelajaran untuk mata kuliah Mobile Programming. Pembayaran berjalan di mode **Sandbox** (simulasi), jadi jangan dipakai untuk transaksi sungguhan.

## Tampilan aplikasi

| Masuk | Beranda | Checkout |
| :---: | :---: | :---: |
| <img src="docs/screenshots/masuk.png" width="230" alt="Halaman Masuk"> | <img src="docs/screenshots/beranda.png" width="230" alt="Halaman Beranda"> | <img src="docs/screenshots/checkout.png" width="230" alt="Halaman Checkout"> |

| Pesanan | Profil | Panel Admin |
| :---: | :---: | :---: |
| <img src="docs/screenshots/pesanan.png" width="230" alt="Halaman Pesanan"> | <img src="docs/screenshots/profil.png" width="230" alt="Halaman Profil"> | <img src="docs/screenshots/admin.png" width="230" alt="Halaman Panel Admin"> |

| Game: Pasukan | Game: Bos | Game: Senjata |
| :---: | :---: | :---: |
| <img src="docs/screenshots/game_pasukan.png" width="230" alt="Mini-game: pasukan"> | <img src="docs/screenshots/game_bos.png" width="230" alt="Mini-game: bos"> | <img src="docs/screenshots/game_senjata.png" width="230" alt="Mini-game: senjata baru"> |

Data pada gambar adalah data contoh.

## Fitur

**Pelanggan**

- Daftar dengan verifikasi OTP email, masuk dengan email atau Google, dan reset kata sandi
- Katalog dengan pencarian, filter merek dan kategori, serta pilihan warna produk
- Keranjang, wishlist lokal (SQLite), dan beberapa alamat tersimpan
- Checkout dengan alamat dari GPS atau peta, dan ongkir berdasarkan jarak
- Pembayaran Midtrans Snap di dalam aplikasi
- Riwayat pesanan, pelacakan status, notifikasi, dan email transaksi
- Profil dengan foto dari kamera atau galeri
- Mini-game *survival* dengan karakter 3D, empat jenis senjata, dua jalur kiri-kanan, serta kontrol sentuh dan giroskop
- Poin belanja: setiap 60 menit bermain mendapat 10 poin (1 poin = Rp1), bisa ditukar saat checkout

**Admin**

- Kelola status pesanan, nomor resi, dan riwayat pengiriman
- Batalkan pesanan yang belum dikirim, lengkap dengan alasan; stok kembali otomatis
- Kelola stok produk

Ongkir dan nomor resi dihitung oleh aplikasi, belum terhubung ke layanan kurir sungguhan. Pengembalian dana untuk pesanan yang sudah dibayar lalu dibatalkan juga belum otomatis, jadi dilakukan manual.

## Teknologi

| Bagian | Teknologi |
| :--- | :--- |
| Aplikasi | Flutter, Dart, Riverpod |
| Akun dan data | Firebase Authentication, Cloud Firestore |
| Data lokal | SQLite (`sqflite`) |
| Backend | Node.js di Vercel (`midtrans-backend/`) |
| Pembayaran | Midtrans Snap (Sandbox) |
| Email | Nodemailer dengan Gmail |
| Foto profil | `image_picker`, disimpan di Firestore (maks. 500 KB) |
| Peta dan lokasi | OpenStreetMap (`flutter_map`), `geolocator`, `geocoding` |

## Menjalankan aplikasi

**Yang dibutuhkan:** Flutter dengan Dart 3.14 atau lebih baru, JDK 17, Android SDK, serta perangkat atau emulator Android.

1. Clone repository dan pasang dependensi.

   ```bash
   git clone <URL_REPOSITORY>
   cd digistore
   flutter pub get
   ```

2. Siapkan proyek Firebase sendiri.
   - Aktifkan **Authentication** (Email/Password dan Google) serta **Cloud Firestore**.
   - Daftarkan aplikasi Android dengan package `com.digistore.app`.
   - Tambahkan SHA-1 komputer Anda supaya login Google berfungsi.
   - Simpan `google-services.json` di `android/app/`.
   - Pasang [aturan Firestore](firestore.rules): `npx firebase deploy --only firestore:rules`. Ulangi setiap kali file ini berubah.

3. Siapkan backend (lihat bagian berikutnya), lalu isi alamatnya pada `defaultBackendBaseUrl` di [`midtrans_config.dart`](lib/core/config/midtrans_config.dart).

4. Jalankan.

   ```bash
   flutter run
   ```

Katalog contoh dibuat otomatis saat **admin** membuka beranda dan koleksi `brands` masih kosong.

### Mengaktifkan admin

Daftar lewat aplikasi, lalu ubah `role` menjadi `admin` pada dokumen `users/{uid}` di Firebase Console. Menu admin akan muncul di tab **Saya**.

## Menyiapkan backend

Backend menyimpan kunci rahasia supaya tidak ikut terbungkus di aplikasi. Deploy folder `midtrans-backend` ke Vercel:

```bash
cd midtrans-backend
npx vercel --prod
```

Isi Environment Variables berikut di dashboard Vercel, lalu deploy ulang:

| Variabel | Isi |
| :--- | :--- |
| `MIDTRANS_SERVER_KEY` | Server key Midtrans Sandbox |
| `MIDTRANS_IS_PRODUCTION` | `false` |
| `GMAIL_USER` | Alamat Gmail pengirim |
| `GMAIL_APP_PASSWORD` | App Password Gmail, bukan kata sandi akun |
| `OTP_SECRET` | Teks acak yang panjang untuk menandatangani OTP |
| `FIREBASE_SERVICE_ACCOUNT` | Isi JSON service account Firebase, untuk reset kata sandi, verifikasi harga, dan status pesanan |

Jangan simpan nilai di atas di dalam aplikasi atau repository.

| Endpoint | Fungsi |
| :--- | :--- |
| `POST /api/create-transaction` | Membuat transaksi Midtrans Snap |
| `GET /api/status` | Mengecek status pembayaran |
| `POST /api/webhook` | Menerima notifikasi Midtrans dan memperbarui pesanan |
| `POST /api/send-otp`, `POST /api/verify-otp` | OTP pendaftaran |
| `POST /api/send-reset-otp`, `POST /api/reset-password-otp` | Reset kata sandi |
| `POST /api/send-email` | Email transaksi (perlu login) |

Di dashboard Midtrans, isi **Payment Notification URL** dengan `https://<alamat-backend>/api/webhook` supaya status pesanan berubah tanpa membuka aplikasi.

## Pengujian

```bash
flutter analyze
flutter test
```

Tes otomatis mencakup model data, format Rupiah, pemetaan status Midtrans, mini-game yang dimainkan otomatis sampai selesai, tata letak halaman masuk dan daftar, alur stok dan status pesanan, panel pesanan admin, foto profil, serta poin game. Hasil pengujian manual ada di [tabel pengujian](docs/TABEL_PENGUJIAN_DAN_BUG.md).

## Build APK

```bash
flutter build apk --release
```

Hasilnya ada di `build/app/outputs/flutter-apk/app-release.apk`. Build release masih memakai kunci debug, jadi belum bisa diunggah ke Play Store.

## Struktur proyek

```text
lib/
├── core/        # Tema, konfigurasi, SQLite, notifikasi, email
└── features/    # auth, home, product, cart, checkout, orders,
                 # profile, wishlist, game
midtrans-backend/  # API pembayaran, OTP, dan email (Vercel)
tool/game_art/     # Pembuat gambar mini-game (C++ dan Python)
docs/              # Panduan, dokumentasi API, dan pengujian
test/              # Unit test dan widget test
```

## Dokumentasi

- [Buku saku lengkap (HTML)](docs/DOKUMENTASI_DIGISTORE.html), unduh lalu buka di browser
- [Buku panduan pengguna](docs/BUKU_PANDUAN_PENGGUNA.md)
- [API dan database](docs/DOKUMENTASI_API_DAN_DATABASE.md)
- [Pengujian dan catatan bug](docs/TABEL_PENGUJIAN_DAN_BUG.md)
- [Makalah](docs/MAKALAH_DIGISTORE.md)
