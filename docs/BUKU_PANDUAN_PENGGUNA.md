# Buku Panduan Penggunaan Aplikasi — DigiStore

Versi Dokumen: `1.0.0` (sesuai aplikasi DigiStore `v1.0.0+1`)

---

## 1. Pengenalan

**DigiStore** adalah aplikasi *mobile e-commerce* perangkat digital (Smartphone, Tablet, dan Laptop). Aplikasi ini ditujukan untuk dua jenis pengguna:
1. **Pelanggan (`customer`):** Mencari dan membeli gadget, menyimpan *wishlist* offline, menentukan alamat pengiriman di peta OpenStreetMap, membayar via Midtrans Sandbox, melacak pesanan, serta bermain mini-game.
2. **Admin (`admin`):** Memiliki seluruh akses pelanggan ditambah **Panel Admin • Kelola Pesanan** dan **Panel Admin • Kelola Stok**.

---

## 2. Persiapan

- **Perangkat:** Smartphone atau Emulator Android dengan koneksi internet aktif (untuk Firebase, OpenStreetMap, dan Midtrans Sandbox).
- **Izin Perangkat:** Berikan izin **Lokasi (GPS)** saat menggunakan fitur *Lokasi Saya* dan izin **Notifikasi** pada Android 13+.
- **Instalasi:** Pasang file APK hasil build (`flutter build apk`) atau jalankan langsung via `flutter run`.
- **Akun Uji:**
  - **Akun Customer:** Daftar akun baru di halaman **Register** atau gunakan **Masuk dengan Google** (role default: `customer`).
  - **Akun Admin:** Gunakan akun yang field `role`-nya telah diubah menjadi `"admin"` pada koleksi Firestore `users/{uid}` *(jangan cantumkan password asli di dokumen publik)*.

---

## 3. Memulai (Login, Register & Logout)

1. Buka aplikasi **DigiStore**.
2. **Mendaftar Akun Baru:** Tekan tautan **Daftar** di layar Login → isi Nama, Email, No. Telepon, dan Password → tekan **Daftar**.
3. **Masuk:** Isi Email & Password yang terdaftar lalu tekan **Masuk**, atau tekan tombol **Masuk dengan Google**.
4. **Lupa Password:** Tekan **Lupa Password?**, masukkan email terdaftar, lalu masukkan kode OTP 6 digit dari email dan buat kata sandi baru.
5. **Keluar (Logout):** Buka tab **Saya** → gulir ke bawah → tekan **Keluar** → konfirmasi pada dialog.

> `[Screenshot: Halaman Login, Register, dan Lupa Password]`

---

## 4. Navigasi Menu Utama (Bottom Navigation Bar)

| Tab | Ikon | Fungsi |
| :--- | :--- | :--- |
| **Beranda** | Rumah | Banner promo, filter merek & kategori, pencarian, dan katalog produk. |
| **Keranjang** | Tas Belanja *(dengan badge jumlah item)* | Daftar item belanja, ubah jumlah, hapus item, dan lanjut ke Checkout. |
| **Pesanan** | Struk *(dengan badge pesanan menunggu bayar)* | Daftar pesanan *real-time*, detail pesanan, cek status Midtrans, dan bayar ulang. |
| **Game** | Gamepad | Mini-game *Last War: Survival Squad* (sentuh atau miringkan HP dengan gyroscope). |
| **Saya** | Profil | Informasi akun, foto profil (ketuk untuk mengganti atau menghapus), Edit Profil, Alamat Tersimpan, Pesanan Saya, menu **Panel Admin** (khusus `admin`), dan tombol Keluar. |

---

## 5. Tutorial Fitur Utama

### 5.1 Mencari & Memilih Produk (Beranda → Rincian Perangkat)
1. Buka tab **Beranda**.
2. Ketik kata kunci pada kolom pencarian atau pilih filter merek (`Apple`, `Samsung`, `Xiaomi`) dan kategori (`Semua`, `Smartphone`, `Tablet`, `Laptop`).
3. Ketuk kartu produk untuk membuka halaman **Rincian Perangkat**.
4. Pilih varian/warna yang tersedia, lalu tekan **Tambah ke Keranjang** (atau ikon hati untuk menyimpan ke **Wishlist** offline).

> `[Screenshot: Beranda dan Rincian Perangkat]`

### 5.2 Mengelola Wishlist Offline (SQLite)
1. Buka tab **Saya** → **Favorit Saya**.
2. Produk yang disimpan tetap dapat dilihat meskipun perangkat sedang *offline*.
3. Pengguna dapat menambahkan/mengedit catatan pribadi pada tiap produk atau menghapus produk dari daftar.

> `[Screenshot: Halaman Wishlist]`

### 5.3 Mengatur Alamat dengan GPS & Peta OpenStreetMap
1. Buka tab **Keranjang** → tekan **Checkout**.
2. Pada bagian alamat:
   - Tekan **Lokasi Saya** untuk mengambil koordinat GPS otomatis, **atau**
   - Tekan **Pinpoint di Peta** untuk membuka peta OpenStreetMap, cari nama jalan/lokasi atau geser peta hingga pin tepat di titik pengantaran, lalu tekan konfirmasi.
3. Anda juga dapat menyimpan banyak alamat dari menu **Saya → Alamat Tersimpan**.

> `[Screenshot: Halaman Checkout dan AddressMapPickerScreen]`

### 5.4 Membayar dengan Midtrans Sandbox
1. Di halaman **Checkout**, pilih metode pengiriman (ongkir dihitung dari jarak alamat, atau gratis dengan **Ambil di Gerai Resmi DigiStore**).
2. Tekan **Buat Pesanan & Bayar (Midtrans)**.
3. Pada layar **WebView Midtrans Snap**, pilih metode pembayaran simulasi (mis. Virtual Account / GoPay / QRIS).
4. Selesaikan simulasi pembayaran melalui halaman **Midtrans Payment Simulator**, lalu tekan **Selesai**.
5. Buka tab **Pesanan** untuk memastikan status berubah dari `Menunggu Pembayaran` menjadi `Diproses` (tekan **Cek Status** jika belum berubah). Jika halaman pembayaran sempat gagal dimuat, tekan **Bayar** untuk membukanya lagi.

> `[Screenshot: WebView Midtrans Snap dan Halaman Pesanan]`

### 5.5 Memainkan Mini-Game Survival Squad
1. Buka tab **Game**.
2. Tekan **Mulai Bertahan**.
3. Ketuk sisi kiri atau kanan layar (atau miringkan perangkat jika gyroscope aktif) untuk memindahkan pasukan ke jalur kiri atau kanan, melewati gerbang biru (`+` / `×`), menembak gerbang merah agar berubah menjadi biru, menghancurkan barel *upgrade* senjata, dan bertahan dari zombie hingga waktu habis.
4. Waktu bermain dijumlahkan dari semua permainan. Setiap 60 menit Anda mendapat 10 poin. Saldo poin terlihat di layar awal game dan di tab **Saya**.
5. Saat checkout, nyalakan **Tukar Poin Game** untuk memotong tagihan (1 poin = Rp1, sisa tagihan minimal Rp10.000). Poin kembali jika pesanan dibatalkan.

> `[Screenshot: Mini-Game Last War: Survival Squad]`

### 5.6 Fitur Khusus Admin — Kelola Pesanan
1. Login dengan akun ber-role `admin`.
2. Buka tab **Saya** → pilih **Panel Admin • Kelola Pesanan**.
3. Gunakan *filter chip* di atas (`Semua`, `Menunggu Pembayaran`, `Diproses`, `Dikirim`, `Selesai`, `Dibatalkan`).
4. Tekan tombol aksi pada kartu pesanan:
   - **Proses Pesanan** (`Menunggu Pembayaran` → `Diproses`) atau **Batalkan Pesanan** (mengembalikan stok produk secara otomatis). Pesanan `Diproses` juga bisa dibatalkan; jika sudah dibayar, dana dikembalikan secara manual.
   - **Tandai Dikirim** (`Diproses` → `Dikirim`).
   - **Tandai Selesai** (`Dikirim` → `Selesai`).

> `[Screenshot: Panel Admin • Kelola Pesanan]`

### 5.7 Fitur Khusus Admin — Kelola Stok Produk
1. Login dengan akun ber-role `admin`.
2. Buka tab **Saya** → pilih **Panel Admin • Kelola Stok**.
3. Gunakan kolom pencarian untuk menemukan produk berdasarkan nama atau kategori.
4. Perhatikan lencana warna stok: **Hijau** (> 5), **Kuning** (1–5), **Merah** (`Stok Habis`).
5. Perbarui stok dengan dua cara:
   - **Tambah Cepat:** Tekan tombol **`+1`**, **`+5`**, atau **`+10`** untuk menambah stok secara instan.
   - **Atur Kustom:** Tekan **`Atur Stok`**, pilih mode **`Tambah (+)`** atau **`Atur Total (=)`**, masukkan angka, lalu tekan **Simpan**.

> `[Screenshot: Panel Admin • Kelola Stok & Dialog Atur Stok]`

---

## 6. Troubleshooting (Pemecahan Masalah Umum)

| Gejala / Pesan Error | Penyebab Umum | Solusi |
| :--- | :--- | :--- |
| `Kredensial Midtrans Sandbox belum diatur di file .env` | File `.env` belum dibuat atau `MIDTRANS_SERVER_KEY` kosong/placeholder. | Salin `.env.example` ke `.env`, isi Server Key & Client Key Sandbox yang valid, lalu jalankan ulang aplikasi. |
| `Gagal masuk dengan Google` / token tidak tersedia | Fingerprint SHA-1 debug/release belum terdaftar di Firebase Console. | Daftarkan SHA-1 di **Firebase Console → Project Settings**, unduh ulang `google-services.json`, lalu build ulang. |
| Peta OpenStreetMap tidak tampil / alamat kosong | Koneksi internet terputus atau izin lokasi ditolak. | Pastikan internet aktif, nyalakan GPS, dan izinkan akses lokasi di Pengaturan Aplikasi Android. |
| `Stok tidak mencukupi` saat Checkout | Jumlah barang di keranjang melebihi stok terbaru di Firestore. | Kurangi jumlah item di keranjang atau minta admin menambah stok melalui **Panel Admin • Kelola Stok**. |
| Menu **Panel Admin** tidak muncul | Field `role` pada dokumen `users/{uid}` belum bernilai `"admin"`. | Ubah field `role` menjadi `"admin"` di Firebase Console lalu muat ulang profil. |

---

## 7. Bantuan & Kontak

Jika menemukan kendala atau *bug* selama penggunaan maupun pengujian, laporkan dengan menyertakan **tangkapan layar**, **langkah reproduksi**, dan **perangkat/versi Android** ke:
- **Pengembang / Tim:** `[Isi Nama & Email / Kontak Dukungan]`
- **Repository Issues:** `[Isi Tautan Issues Repository]`
