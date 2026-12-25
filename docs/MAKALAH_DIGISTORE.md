# MAKALAH PROJECT AKHIR MOBILE PROGRAMMING

## Aplikasi E-Commerce Perangkat Digital **DigiStore**
*Integrasi Flutter, Firebase (Authentication & Cloud Firestore), SQLite, Geolocation & Peta Pinpoint OpenStreetMap, Midtrans Sandbox (Snap API), serta Mini-Game Interaktif*

| Keterangan | Isi |
| :--- | :--- |
| **Nama Project** | DigiStore (v1.0.0+1 • `com.digistore.app`) |
| **Platform Target** | Android (Flutter / Dart `^3.14.0`, Java 17) |
| **Nama Mahasiswa / Tim** | `[Isi Nama Lengkap & NIM]` |
| **Mata Kuliah** | Mobile Programming |
| **Dosen Pengampu** | `[Isi Nama Dosen Pengampu]` |
| **Program Studi / Institusi** | `[Isi Program Studi & Nama Institusi]` |
| **Repository** | `[Isi Tautan Repository]` |
| **Video Demonstrasi** | `[Isi Tautan YouTube]` |

---

## Abstrak

Transaksi jual-beli perangkat digital seperti *smartphone*, tablet, dan laptop membutuhkan katalog yang terstruktur, informasi stok yang akurat secara *real-time*, penentuan titik alamat pengiriman yang presisi, serta metode pembayaran non-tunai yang terintegrasi. **DigiStore** dikembangkan sebagai aplikasi *mobile e-commerce* berbasis **Flutter** untuk menjawab kebutuhan tersebut. Metode pengembangan mencakup analisis kebutuhan berbasis peran (*customer* dan *admin*), perancangan antarmuka berbasis Material 3 dengan *feature-first layered architecture*, integrasi **Firebase Authentication** (Email/Password & Google Sign-In) dan **Cloud Firestore** dengan transaksi stok atomik (`runTransaction`), penyimpanan *wishlist* offline menggunakan **SQLite** (`sqflite`), pemilihan alamat menggunakan **GPS Geolocation** dan **OpenStreetMap**, serta pembayaran melalui **Midtrans Sandbox (Snap API)**. Aplikasi juga dilengkapi **Panel Admin** untuk manajemen status pesanan dan penambahan stok produk langsung dari aplikasi, serta mini-game *Last War: Survival Squad*. Hasil implementasi menunjukkan seluruh alur utama mulai dari autentikasi, pengelolaan katalog/keranjang, penentuan alamat di peta, simulasi pembayaran, hingga pengelolaan pesanan dan stok oleh admin dapat berjalan secara terstruktur. Hasil pengujian otomatis dan skenario uji *black-box* didokumentasikan pada laporan pengujian terpisah.

**Kata kunci:** *e-commerce*, Flutter, Firebase, Cloud Firestore, SQLite, OpenStreetMap, Midtrans Sandbox, *feature-first architecture*.

---

## I. PENDAHULUAN

### 1.1 Latar Belakang
Perkembangan perdagangan elektronik (*e-commerce*) untuk perangkat elektronik resmi menuntut proses belanja yang cepat, akurat, dan transparan. Tanpa sistem terintegrasi, pengguna sering menghadapi kendala seperti ketidaksesuaian stok saat *checkout*, kesulitan menentukan titik lokasi pengantaran yang akurat hanya dari teks alamat, serta tidak adanya mekanisme pelacakan status pembayaran dan pesanan secara *real-time*. Di sisi pengelola toko (*admin*), pembaruan status pesanan dan penambahan stok produk secara manual langsung ke basis data berisiko menimbulkan kesalahan input dan memperlambat operasional.

Berdasarkan kebutuhan tersebut, dibangun aplikasi mobile **DigiStore** menggunakan Flutter yang memadukan layanan *cloud real-time* Firebase, penyimpanan lokal SQLite, pemetaan interaktif OpenStreetMap, gerbang pembayaran Midtrans Sandbox, serta panel admin terintegrasi.

### 1.2 Rumusan Masalah
1. Bagaimana merancang dan membangun aplikasi *mobile e-commerce* perangkat digital yang responsif dan mudah dipelihara?
2. Bagaimana menjaga konsistensi stok produk secara *real-time* saat beberapa transaksi *checkout* atau pembatalan terjadi?
3. Bagaimana memudahkan pengguna menentukan lokasi pengiriman secara presisi melalui GPS dan peta interaktif?
4. Bagaimana mengintegrasikan simulasi pembayaran non-tunai (*payment gateway*) serta memetakan status transaksi ke pesanan?
5. Bagaimana menyediakan fitur pengelolaan pesanan dan penambahan stok produk bagi *admin* langsung di dalam aplikasi tanpa mengakses basis data secara manual?

### 1.3 Tujuan
1. Membangun aplikasi *mobile* **DigiStore** berbasis Flutter dengan arsitektur modular *feature-first* dan *state management* Riverpod.
2. Menyediakan autentikasi multi-metode (`customer` dan `admin`), katalog dinamis, *wishlist* lokal (SQLite), keranjang, *checkout* atomik, dan pelacakan pesanan *real-time*.
3. Mengintegrasikan GPS Geolocation, *reverse geocoding*, dan peta interaktif OpenStreetMap untuk pemilihan titik alamat.
4. Mengintegrasikan **Midtrans Sandbox (Snap API & Status API)** melalui *in-app WebView* dan sinkronisasi status otomatis.
5. Menyediakan **Panel Admin** untuk memperbarui status pesanan dan menambah/mengatur stok produk secara aman di dalam aplikasi.

### 1.4 Manfaat
- **Bagi Pelanggan (`customer`):** Mempermudah pencarian gadget resmi, penyimpanan *wishlist* secara offline, penentuan alamat akurat di peta, pembayaran non-tunai, serta pelacakan status pesanan.
- **Bagi Pengelola (`admin`):** Mempercepat pemrosesan pesanan (`Menunggu Pembayaran` → `Diproses` → `Dikirim` → `Selesai` / `Dibatalkan`) dan pembaruan stok produk langsung dari aplikasi.
- **Bagi Pengembang:** Menjadi referensi implementasi Flutter + Riverpod + Firebase + SQLite + OpenStreetMap + Midtrans Sandbox dalam satu aplikasi *end-to-end*.

### 1.5 Scope / Ruang Lingkup

**Termasuk dalam Ruang Lingkup (v1.0.0+1):**
- Target platform utama **Android** (Flutter / Dart `^3.14.0`, Java 17).
- Autentikasi Email/Password, Google Sign-In, Lupa Password, serta 2 *role* (`customer` dan `admin`).
- Beranda dengan *Hero Banner Carousel*, *Brand Hub* (Apple, Samsung, Xiaomi), filter kategori (`Semua`, `Smartphone`, `Tablet`, `Laptop`), pencarian, dan *auto-seeding* katalog awal.
- *Wishlist* lokal offline menggunakan SQLite (CRUD penuh).
- Keranjang belanja, buku alamat tersimpan, GPS Geolocation, *reverse geocoding*, dan *Pinpoint* OpenStreetMap.
- *Checkout* dengan transaksi stok atomik, ongkir statis (`Kurir Ekspres Rp 25.000` / `Ambil di Gerai Gratis`), serta pembayaran **Midtrans Sandbox**.
- Pelacakan pesanan *real-time*, pembatalan dengan pengembalian stok atomik, dan notifikasi lokal.
- **Panel Admin:** Kelola Pesanan (`AdminOrdersScreen`) dan Kelola Stok Produk (`AdminStockScreen`).
- Fitur hiburan mini-game *Last War: Survival Squad* dengan kontrol sentuh dan gyroscope.

**Di Luar Ruang Lingkup (v1.0.0+1):**
- Pembayaran mode *Production* (transaksi uang riil).
- *Webhook server-side* (Firebase Cloud Functions) untuk pembaruan status saat aplikasi tertutup.
- Perhitungan ongkos kirim dinamis dari API ekspedisi eksternal.
- Penambahan/penghapusan produk baru secara penuh (CMS gambar/varian) dan pembuatan akun `admin` langsung dari UI (role `admin` masih diatur di Firestore).
- Konfigurasi Firebase untuk Web/Desktop/iOS (`lib/firebase_options.dart` belum disertakan).

### 1.6 Daftar Kebutuhan Sistem

| ID | Jenis | Kebutuhan | Cara Verifikasi |
| :--- | :--- | :--- | :--- |
| **F-01** | Fungsional | Pengguna dapat mendaftar, login (Email/Password & Google), reset password, dan logout. | Uji login valid/invalid, register, logout (`TC-01` s/d `TC-04`) |
| **F-02** | Fungsional | Pengguna dapat melihat katalog, banner, filter merek/kategori, dan mencari produk. | Uji filter & pencarian (`TC-05`, `TC-06`) |
| **F-03** | Fungsional | Pengguna dapat menyimpan, mengedit catatan, dan menghapus *wishlist* lokal (SQLite). | Uji CRUD wishlist & restart app (`TC-07`) |
| **F-04** | Fungsional | Pengguna dapat menambah, mengubah jumlah, dan menghapus item keranjang. | Uji keranjang (`TC-08`) |
| **F-05** | Fungsional | Pengguna dapat memilih alamat lewat GPS atau *Pinpoint* OpenStreetMap & menyimpannya. | Uji GPS & map picker (`TC-09`, `TC-10`) |
| **F-06** | Fungsional | Sistem mengurangi stok dan membuat pesanan secara atomik saat *checkout*. | Uji checkout & stok berkurang/kurang (`TC-11`, `TC-12`) |
| **F-07** | Fungsional | Pengguna dapat membayar via Midtrans Snap WebView dan mengecek status transaksi. | Uji Snap & Cek Status (`TC-13`, `TC-14`) |
| **F-08** | Fungsional | Pembatalan pesanan mengembalikan stok produk secara atomik (hanya sekali). | Uji batal pesanan (`TC-15`) |
| **F-09** | Fungsional | Admin dapat mengubah status pesanan (`Diproses` → `Dikirim` → `Selesai` / `Dibatalkan`). | Uji login admin & Panel Pesanan (`TC-16`) |
| **F-10** | Fungsional | Admin dapat mencari produk, menambah stok cepat (`+1/+5/+10`), dan mengatur total stok. | Uji Panel Kelola Stok (`TC-17`) |
| **F-11** | Fungsional | Pengguna dapat memainkan mini-game *Survival Squad* dengan sentuh/gyroscope. | Uji tab Game (`TC-18`) |
| **NF-01** | Nonfungsional | Aplikasi menampilkan pesan kesalahan jelas saat input kosong/invalid atau offline. | Uji validasi & mode offline (`TC-02`, `TC-19`) |
| **NF-02** | Nonfungsional | Kredensial rahasia (`.env`, API key lokal) tidak disertakan ke repository publik. | Audit `.env.example` & `.gitignore` |
| **NF-03** | Nonfungsional | Navigasi 5 tab konsisten, responsif, dan mendukung `disableAnimationsOf`. | Uji navigasi & UI/UX (`TC-20`) |
| **NF-04** | Nonfungsional | Pembaruan data Firestore tercermin secara *real-time* di UI melalui Riverpod. | Uji perubahan stok/status antar layar |

---

## II. LANDASAN TEORI

1. **Flutter & Dart (`^3.14.0`):** Framework lintas platform berbasis *widget* dari Google yang mengompilasi kode Dart ke *native ARM* untuk performa antarmuka halus dan konsisten. Dipilih karena ekosistem *plugin* Firebase, peta, SQLite, dan sensor yang matang.
2. **Feature-First Layered Architecture & Repository Pattern:** Memisahkan modul berdasarkan domain fitur (`auth`, `home`, `product`, `cart`, `checkout`, `orders`, `profile`, `wishlist`, `game`) dengan tiga lapisan (`presentation`, `domain`, `data`) sehingga perubahan logika backend tidak merusak antarmuka.
3. **Reactive State Management (Riverpod `^3.5.0`):** Menggunakan `Provider` dan `StreamProvider` untuk menghubungkan *stream* Firebase langsung ke *widget* secara reaktif dan mudah diuji.
4. **Cloud Firestore & Transaksi Atomik:** Basis data NoSQL *real-time*. Operasi `runTransaction` menjamin konsistensi data ketika beberapa langkah pembacaan dan penulisan stok/pesanan dilakukan bersamaan.
5. **SQLite (`sqflite`):** Basis data relasional lokal ringan pada perangkat untuk menyimpan *wishlist* pengguna beserta catatan pribadinya agar tetap dapat diakses secara offline.
6. **Geolocation & OpenStreetMap (`flutter_map`):** Alternatif peta terbuka tanpa biaya *billing* tile dasar, dipadukan dengan `geolocator` dan `geocoding` untuk konversi koordinat GPS ↔ alamat teks.
7. **Midtrans Snap API:** *Payment gateway* populer di Indonesia yang menyediakan antarmuka pembayaran terpadu (VA, e-wallet, QRIS, kartu) melalui *redirect URL* / WebView dan API verifikasi status transaksi.

---

## III. METODOLOGI & PERANCANGAN

### 3.1 Tahapan Pengembangan
1. **Riset & Analisis:** Mengidentifikasi alur belanja *e-commerce* elektronik dan kebutuhan operasional admin (status pesanan & stok).
2. **Perancangan:** Menyusun *user flow*, struktur data Firestore/SQLite, *design system* Material 3, dan *wireframe* layar utama.
3. **Implementasi Modular:** Membangun modul `core` dan fitur bertahap (`auth` → `home` → `product` → `wishlist` → `cart` → `checkout` → `orders` → `profile` & admin → `game`).
4. **Integrasi:** Menghubungkan Firebase Auth/Firestore, OpenStreetMap/GPS, Midtrans Sandbox, notifikasi lokal, dan gyroscope.
5. **Pengujian & Perbaikan:** Menjalankan `flutter analyze`, `flutter test`, dan pengujian *black-box* per skenario (`TC-01` s/d `TC-20`).
6. **Dokumentasi & Publikasi:** Menyusun `README.md`, makalah, dokumentasi API, buku panduan, dan video demonstrasi.

### 3.2 User Flow Utama

```mermaid
flowchart TD
    A["Buka Aplikasi"] --> B{"Sudah Login?"}
    B -- Tidak --> C["Login / Register / Google Sign-In"]
    C -- Gagal --> C1["Tampil Pesan Error Validasi"]
    C1 --> C
    C -- Berhasil --> D["Main Navigation (5 Tab)"]
    B -- Ya --> D

    D --> E["Beranda: Cari / Filter / Pilih Produk"]
    E --> F["Detail Produk"]
    F --> G["Simpan ke Wishlist (SQLite)"]
    F --> H["Tambah ke Keranjang (Firestore)"]

    H --> I["Keranjang -> Checkout"]
    I --> J["Pilih Alamat (GPS / Pinpoint OpenStreetMap)"]
    J --> K{"Stok Cukup?"}
    K -- Tidak --> K1["Transaksi Ditolak + Pesan Error"]
    K -- Ya --> L["Buat Order Atomik & Panggil Midtrans Snap"]
    L --> M["WebView Pembayaran Midtrans"]
    M --> N["Tab Pesanan: Cek Status / Bayar / Batal"]

    D --> O["Tab Saya (Profil)"]
    O --> P{"Role == 'admin'?"}
    P -- Ya --> Q["Panel Admin: Kelola Pesanan"]
    P -- Ya --> R["Panel Admin: Kelola Stok"]
```

### 3.3 Arsitektur Logis Aplikasi

```mermaid
flowchart LR
    UI["Presentation Layer\n(Screens & Widgets)"] --> STATE["State Layer\n(Riverpod Providers / Streams)"]
    STATE --> DATA["Data / Repository Layer\n(Auth, Catalog, Cart, Order, Midtrans, Location, SQLite)"]
    DATA --> CLOUD["Cloud & External Services\n(Firebase, Midtrans Sandbox, OpenStreetMap)"]
    DATA --> LOCAL["Local Device\n(SQLite digistore_local.db, GPS, Gyroscope)"]
```

### 3.4 Design System (Palet Warna & Komponen)

| Token (`DigiTheme`) | Kode Hex | Penggunaan |
| :--- | :--- | :--- |
| `canvas` | `#FAFAFA` | Latar belakang utama layar |
| `surface` | `#FFFFFF` | Latar kartu, `AppBar`, kolom input, *bottom navbar* |
| `inkPrimary` | `#0F1115` | Judul, teks utama, tombol aksi utama |
| `inkSecondary` | `#5A606E` | Teks deskripsi & label sekunder |
| `accent` | `#0057FF` | Aksen utama, badge, menu admin, tab aktif |
| `discountRed` | `#D92D20` | Label diskon, error validasi, badge stok habis |
| `borderSubtle` | `#E5E7EB` | Garis tepi kartu, input, pemisah |
| *Status Selesai / Aman* | `#067647` | Status selesai, notifikasi sukses, badge stok aman |

### 3.5 Wireframe Layar Utama & Navigasi

```text
+-------------------------------------------------------+
| digistore                         [Wishlist] [Cari]   |
+-------------------------------------------------------+
| [ HERO BANNER CAROUSEL                              ] |
+-------------------------------------------------------+
| Mitra Resmi:  [Semua] [Apple] [Samsung] [Xiaomi]      |
| Kategori:     [Semua] [Smartphone] [Tablet] [Laptop]  |
+-------------------------------------------------------+
| +-----------------------+ +-----------------------+   |
| | [-6%] Gambar Produk   | | [-8%] Gambar Produk   |   |
| | MacBook Pro 14" M3    | | Xiaomi 14 Ultra       |   |
| | Rp 29.999.000         | | Rp 18.499.000         |   |
| +-----------------------+ +-----------------------+   |
+-------------------------------------------------------+
| [Beranda] [Keranjang] [Pesanan] [Game] [Saya]         |
+-------------------------------------------------------+
```

> `[Lampiran Gambar: Tempelkan wireframe/mockup tiap layar — Login, Beranda, Detail Produk, Wishlist, Keranjang, Checkout, Peta Pinpoint, Midtrans WebView, Pesanan, Game, Profil, Admin Pesanan, dan Admin Stok]`

---

## IV. HASIL & PEMBAHASAN

### 4.1 Hasil Implementasi Fitur Utama
1. **Autentikasi & Role (`lib/features/auth/`):** `AuthGate` memantau `authStateProvider` dan mengarahkan pengguna ke `LoginScreen` atau `MainNavigationScreen`. Pendaftaran via email maupun Google Sign-In otomatis membuat dokumen `users/{uid}` dengan `role: 'customer'`.
2. **Katalog & Produk (`lib/features/home/`, `lib/features/product/`):** Menampilkan banner carousel, filter merek dan kategori, pencarian, serta detail produk dengan pilihan varian.
3. **Wishlist Lokal SQLite (`lib/core/database/`, `lib/features/wishlist/`):** Menyimpan produk favorit beserta catatan pengguna pada tabel `wishlist` di `digistore_local.db` (CRUD penuh).
4. **Checkout, Peta & Pembayaran (`lib/features/cart/`, `lib/features/checkout/`):** Transaksi *checkout* menjalankan `runTransaction` untuk membaca dan mengurangi stok secara atomik, mengambil titik koordinat dari GPS/`AddressMapPickerScreen`, lalu membuka Midtrans Snap di *in-app WebView*.
5. **Pelacakan & Panel Admin (`lib/features/orders/`, `lib/features/product/presentation/admin_stock_screen.dart`):**
   - Pengguna dapat memantau status pesanan, melanjutkan pembayaran tertunda, atau membatalkan pesanan (stok dikembalikan otomatis dan flag `stockRestored` mencegah pengembalian ganda).
   - Pengguna dengan `role == 'admin'` memperoleh menu **Panel Admin • Kelola Pesanan** (`AdminOrdersScreen`) dan **Panel Admin • Kelola Stok** (`AdminStockScreen`) dengan pencarian produk, tombol tambah cepat (`+1`, `+5`, `+10`), serta dialog atur stok (`Tambah (+)` / `Atur Total (=)`).
6. **Mini-Game (`lib/features/game/`):** *Last War: Survival Squad* pada tab Game menggunakan `CustomPainter`, kontrol sentuh dan gyroscope (`sensors_plus`), karakter prajurit & zombie humanoid beranimasi, efek partikel, *muzzle flash*, serta gerbang matematika (`+`, `-`, `×`, `÷`).

### 4.2 Integrasi API & Basis Data
Ringkasan lengkap koleksi Cloud Firestore, tabel SQLite, endpoint Midtrans Snap & Status API beserta contoh JSON request-response tersanitasi tersedia pada dokumen [`DOKUMENTASI_API_DAN_DATABASE.md`](DOKUMENTASI_API_DAN_DATABASE.md).

> `[Lampiran Gambar: Tempelkan screenshot Postman/curl pengujian Midtrans Snap API & Status API yang telah disanitasi]`

### 4.3 Ringkasan Hasil Pengujian
Detail lengkap 20 skenario pengujian *black-box*, hasil unit test otomatis, dan format catatan bug tersedia pada dokumen [`TABEL_PENGUJIAN_DAN_BUG.md`](TABEL_PENGUJIAN_DAN_BUG.md).

---

## V. MAINTENANCE / PEMELIHARAAN

### 5.1 Rencana Pemeliharaan
- **Corrective:** Memperbaiki bug yang ditemukan selama pengujian *black-box* maupun penggunaan nyata (mis. penanganan gagal koneksi/timeout Midtrans atau perbaikan tampilan pada ukuran layar kecil).
- **Adaptive:** Menyesuaikan kode terhadap pembaruan SDK Flutter/Dart, kebijakan Google Play/Android terbaru, serta perubahan versi Midtrans API atau Firestore SDK.
- **Perfective:** Memindahkan pembuatan transaksi Midtrans ke Firebase Cloud Functions + *webhook* otomatis, menambahkan fitur CRUD produk lengkap (tambah produk/unggah gambar ke Firebase Storage) untuk admin, serta mengintegrasikan ongkir dinamis.
- **Preventive:** Memperketat Firestore Security Rules untuk koleksi `orders` dan `products`, membersihkan file kredensial lokal dari repository, memperbarui dependensi berkala, serta menambah cakupan *widget test* dan *integration test*.

### 5.2 Log Perubahan

| Versi | Perubahan | Alasan & Bukti |
| :--- | :--- | :--- |
| `v0.1` | Autentikasi Email/Password, katalog awal, dan navigasi dasar. | Fondasi aplikasi *e-commerce*. |
| `v0.2` | Keranjang, *checkout* atomik (`runTransaction`), dan `AddressMapPickerScreen`. | Mencegah *race condition* stok & meningkatkan akurasi alamat. |
| `v0.3` | Integrasi pembayaran Midtrans Sandbox & pelacakan status pesanan. | Mendukung simulasi pembayaran non-tunai *end-to-end*. |
| `v0.4` | Google Sign-In, alamat tersimpan, wishlist SQLite, notifikasi lokal, & mini-game. | Melengkapi kebutuhan UX, persistensi offline, dan fitur sensor. |
| `v0.5` | **Panel Admin** (`AdminOrdersScreen` & `AdminStockScreen`) + peningkatan grafik mini-game humanoid. | Memungkinkan admin memproses pesanan dan menambah stok dari aplikasi. |
| `v1.0` | Sanitasi `.env.example`, pembaruan `README.md`, makalah, dokumentasi API, panduan pengguna, & tabel uji. | Paket final siap demo & pengumpulan. |

---

## VI. PENUTUP

### 6.1 Kesimpulan
Aplikasi **DigiStore** berhasil mengintegrasikan seluruh alur bisnis *e-commerce* perangkat digital secara *end-to-end* menggunakan Flutter, Riverpod, Firebase (Auth & Cloud Firestore), SQLite, OpenStreetMap/Geolocation, dan Midtrans Sandbox. Pembaruan fitur berupa **Panel Admin Kelola Pesanan**, **Panel Admin Kelola Stok**, **Wishlist SQLite**, **Google Sign-In**, dan **Mini-Game Survival** melengkapi pengalaman pengguna dan kemudahan pengelolaan toko.

### 6.2 Saran Pengembangan
1. Memindahkan pemanggilan Midtrans Snap API yang memerlukan `MIDTRANS_SERVER_KEY` ke **backend (Firebase Cloud Functions + Secret Manager)** sekaligus menambahkan *webhook* notifikasi pembayaran.
2. Menerapkan **Firestore Security Rules** produksi untuk membatasi operasi `update` stok dan status pesanan hanya bagi `role == 'admin'`.
3. Menambahkan fitur manajemen katalog penuh (tambah/hapus produk & upload gambar ke Firebase Storage) di Panel Admin serta laporan penjualan.
4. Menambahkan konfigurasi Firebase untuk iOS/Web/Desktop dan memperluas *widget/integration test*.

---

## REFERENSI & LAMPIRAN

- Flutter Documentation: https://docs.flutter.dev/
- Riverpod Documentation: https://riverpod.dev/
- Firebase for Flutter Documentation: https://firebase.google.com/docs/flutter/setup
- Midtrans Snap API Documentation: https://docs.midtrans.com/
- flutter_map & OpenStreetMap Documentation: https://docs.fleaflet.dev/
- **Lampiran 1:** [`DOKUMENTASI_API_DAN_DATABASE.md`](DOKUMENTASI_API_DAN_DATABASE.md)
- **Lampiran 2:** [`TABEL_PENGUJIAN_DAN_BUG.md`](TABEL_PENGUJIAN_DAN_BUG.md)
- **Lampiran 3:** [`BUKU_PANDUAN_PENGGUNA.md`](BUKU_PANDUAN_PENGGUNA.md)
- **Lampiran 4:** `[Tambahkan tangkapan layar demo aplikasi dari perangkat/emulator terbaru]`
