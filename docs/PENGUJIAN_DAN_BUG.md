# Tabel Pengujian & Catatan Bug — DigiStore

Dokumen ini disusun sesuai format **Bab 7 (Testing dan Tabel Pengujian Aplikasi)** pada Panduan Project Akhir Mobile Programming.

> **Petunjuk:** Kolom status pengujian manual di bawah ini sengaja ditandai **`Belum diuji`** agar diisi secara jujur berdasarkan hasil pengujian nyata Anda pada emulator/perangkat fisik, lengkap dengan **tanggal, perangkat, bukti screenshot, dan Bug ID jika gagal**.

---

## 1. Informasi Lingkungan Pengujian
- **Aplikasi**: DigiStore `1.0.0+1` (`com.digistore.app`)
- **Tanggal Uji Manual**: `[Isi tanggal pengujian]`
- **Perangkat / Emulator**: `[Contoh: Android Emulator Pixel 6 / Android 14]`
- **Lokasi Bukti Screenshot**: `docs/screenshots/testing/` *(buat folder dan simpan screenshot uji di sini)*

---

## 2. Pengujian Otomatis (`flutter test`)

Perintah:
```bash
flutter analyze
flutter test
```

| File Test | Cakupan Uji | Hasil |
| :--- | :--- | :--- |
| `test/models_and_utils_test.dart` | `CurrencyFormatterExt`, `ProductModel`, `AddressModel`, `OrderModel`, `MidtransTransactionStatus` | `[Isi hasil terbaru setelah menjalankan flutter test]` |
| `test/fps_game_math_test.dart` | `FpsGameMath.isHit` (dalam/luar radius), `FpsGameMath.clampAim` | `[Isi hasil terbaru setelah menjalankan flutter test]` |
| `test/widget_test.dart` | *Smoke test* `DigiStoreApp` | `[Isi hasil terbaru setelah menjalankan flutter test]` |

---

## 3. Tabel Pengujian Fungsional (Black-Box)

| ID | Jenis | Skenario | Langkah / Input | Hasil Diharapkan | Status | Bukti / Tanggal |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **TC-01** | Fungsional | Registrasi akun baru | Isi nama, email valid, nomor HP, password; tekan Daftar | Akun terbuat di Firebase Auth & Firestore `users/{uid}` dengan `role: "customer"`, masuk Beranda | Belum diuji | - |
| **TC-02** | Fungsional | Login email valid | Masukkan akun terdaftar; tekan Masuk | Berhasil masuk ke `MainNavigationScreen` (tab Beranda) | Belum diuji | - |
| **TC-03** | Validasi | Login password salah | Masukkan email benar & password salah; tekan Masuk | Muncul pesan error yang jelas; tetap di halaman Login | Belum diuji | - |
| **TC-04** | Fungsional | Google Sign-In | Tekan tombol Masuk dengan Google; pilih akun Google | Berhasil autentikasi & masuk Beranda | Belum diuji | - |
| **TC-05** | Validasi | Lupa password | Buka Lupa Password; masukkan email terdaftar & kirim | Pesan konfirmasi pengiriman email reset tampil | Belum diuji | - |
| **TC-06** | Fungsional | Katalog, filter & pencarian | Pilih brand (Apple/Samsung/Xiaomi), filter kategori, ketik kata kunci pencarian | Daftar produk terfilter sesuai pilihan secara real-time | Belum diuji | - |
| **TC-07** | Fungsional | CRUD Wishlist lokal (SQLite) | Tambah produk ke wishlist, ubah catatan, tutup & buka ulang app, lalu hapus | Data wishlist tersimpan lokal (persisten) & dapat diubah/dihapus | Belum diuji | - |
| **TC-08** | Fungsional | Tambah & ubah keranjang | Buka detail produk, pilih varian, tambah ke keranjang, ubah jumlah | Badge keranjang bertambah dan total harga terhitung akurat | Belum diuji | - |
| **TC-09** | Integrasi | Geolocation & Pinpoint Peta | Di Checkout/Alamat, tekan *Lokasi Saya* lalu geser pin di peta OpenStreetMap | Koordinat GPS & teks alamat terisi otomatis via *reverse geocoding* | Belum diuji | - |
| **TC-10** | Fungsional | Alamat tersimpan | Simpan alamat baru, jadikan default, lalu hapus alamat lain | Alamat tersimpan di `users/{uid}/addresses` dan otomatis terpilih saat checkout | Belum diuji | - |
| **TC-11** | Integrasi | Checkout & pembayaran Midtrans | Pilih alamat & kurir, tekan buat pesanan, selesaikan pembayaran di WebView Sandbox | Stok produk berkurang atomik, order tercatat di Firestore, status berubah jadi `Diproses` | Belum diuji | - |
| **TC-12** | Fungsional | Batalkan pesanan & restore stok | Batalkan pesanan berstatus `Menunggu Pembayaran` | Status berubah `Dibatalkan` & stok produk kembali sesuai jumlah item (`stockRestored: true`) | Belum diuji | - |
| **TC-13** | Fungsional | Role Admin — Kelola Pesanan | Login akun `role: "admin"` → Tab Saya → *Panel Admin • Kelola Pesanan* → ubah status | Status pesanan berubah (`Diproses` → `Dikirim` → `Selesai`) dan tersinkron di sisi pelanggan | Belum diuji | - |
| **TC-14** | Fungsional | Role Admin — Kelola Stok | Login akun `role: "admin"` → Tab Saya → *Panel Admin • Kelola Stok* → tekan `+5` atau *Atur Stok* | Nilai `stock` pada Firestore & badge stok di UI bertambah/berubah real-time | Belum diuji | - |
| **TC-15** | Validasi | Role Admin — Input stok tidak valid | Di dialog *Atur Stok*, masukkan huruf / angka negatif / kosong lalu tekan Simpan | Dialog tidak menyimpan perubahan invalid; stok tetap aman | Belum diuji | - |
| **TC-16** | Validasi | Akses Admin oleh Customer | Login akun `role: "customer"` → Tab Saya | Menu *Panel Admin* tidak ditampilkan | Belum diuji | - |
| **TC-17** | Fungsional | Mini-Game Survival | Buka tab Game → tekan *Mulai Bertahan* → geser pasukan & lewati gerbang | Prajurit manusia berjalan & menembak, gerbang mengubah jumlah pasukan, timer & skor berjalan | Belum diuji | - |
| **TC-18** | Kegagalan | Offline / tanpa internet | Matikan Wi-Fi/data saat memuat produk atau checkout | Aplikasi menampilkan error yang jelas dan tidak *crash* | Belum diuji | - |
| **TC-19** | UI/UX | Navigasi 5 Tab & Logout | Pindah antar 5 tab bottom nav lalu logout di tab Saya | Perpindahan tab mulus, badge akurat, logout kembali ke LoginScreen | Belum diuji | - |

---

## 4. Format & Catatan Bug

Gunakan tabel berikut untuk mencatat setiap kendala yang ditemukan saat pengujian:

| Bug ID | Gejala | Langkah Reproduksi | Hasil Ideal | Hasil Aktual | Status Perbaikan |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **BUG-001** | Contoh: Tombol bayar gagal jika `.env` belum terisi | Hapus/kosongkan `MIDTRANS_SERVER_KEY` lalu checkout | Muncul pesan error kredensial Midtrans belum diatur | *(Isi hasil aktual)* | Open / Fixed / Retest / Closed |
| **BUG-002** | `MIDTRANS_SERVER_KEY` masih dibaca dari sisi client (`.env` di `assets:`) | Ekstrak APK dan periksa folder assets | Server key hanya disimpan di backend (Secret Manager) | Saat ini masih berada di client untuk kebutuhan demo Sandbox | Open (Rekomendasi Production) |

---

## 5. Kriteria Kesiapan Demo
- Tidak mengklaim "bebas error 100%" tanpa bukti.
- Seluruh alur utama (`TC-01` s/d `TC-19`) sudah dijalankan dan dicatat status `Pass`/`Fail`-nya.
- Tidak ada bug kritis terbuka yang menghambat skenario demonstrasi.
- Keterbatasan yang belum ditangani (seperti migrasi Server Key Midtrans ke backend Cloud Functions) dicatat secara jujur beserta dampaknya.
