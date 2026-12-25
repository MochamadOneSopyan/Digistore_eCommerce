# Tabel Pengujian & Catatan Bug — DigiStore

Dokumen ini berisi daftar pengujian otomatis, template tabel pengujian *black-box* (sesuai panduan Bab 7 PDF), format catatan *bug*, serta kriteria kesiapan demo.

> **Catatan Kejujuran Pengujian:** Kolom status bertanda **`Belum diuji`** pada tabel *black-box* harus diisi **`Pass` / `Fail`** berdasarkan hasil uji manual nyata pada perangkat/emulator, disertai tanggal, nama perangkat, dan *screenshot* bukti.

---

## 1. Jenis Pengujian yang Dilakukan

1. **Pengujian Otomatis (Unit Test & Static Analysis):** `flutter analyze` dan `flutter test` pada model, utilitas, pemetaan status Midtrans, dan matematika mini-game.
2. **Pengujian Fungsional (*Black-Box*):** Menguji seluruh alur utama dari sudut pandang `customer` dan `admin`.
3. **Pengujian Validasi Input:** Input kosong, format email/angka salah, stok tidak mencukupi.
4. **Pengujian Integrasi:** Firebase Auth, Cloud Firestore (`runTransaction`), SQLite, OpenStreetMap/GPS, dan Midtrans Sandbox.
5. **Pengujian Respons Kegagalan:** Mode *offline* / tidak ada koneksi internet dan timeout.
6. **Pengujian UI/UX & Regresi:** Navigasi 5 tab, konsistensi tampilan, serta verifikasi fitur lama setelah penambahan fitur admin stok & perbaikan mini-game.

---

## 2. Pengujian Otomatis (`flutter test`)

Perintah:
```bash
flutter analyze
flutter test
```

| File Test | Cakupan Uji | Status |
| :--- | :--- | :---: |
| `test/models_and_utils_test.dart` | Formatter Rupiah (`.toRupiah()`), `ProductModel`, `AddressModel`, `OrderModel`, pemetaan `MidtransTransactionStatus` | `[Isi Pass/Fail setelah run]` |
| `test/fps_game_math_test.dart` | Deteksi *hit* radius dan *clamping* koordinat *aim* mini-game | `[Isi Pass/Fail setelah run]` |
| `test/widget_test.dart` | *Smoke test* `DigiStoreApp` | `[Isi Pass/Fail setelah run]` |

*Tanggal pengujian otomatis terakhir:* `[Isi setelah menjalankan flutter test]`

---

## 3. Tabel Pengujian Fungsional / Black-Box

**Informasi Lingkungan Uji Manual:**
- Perangkat / Emulator: `[Contoh: Android Emulator Pixel 6 / HP Android 14]`
- Tanggal Uji: `[DD MMM YYYY]`
- Versi Build: `1.0.0+1`

| ID | Skenario | Langkah / Input | Hasil Diharapkan | Status | Bukti / Catatan |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **TC-01** | Register akun baru | Buka Register; isi Nama, Email valid, No. HP, Password; tekan Daftar | Akun terbuat di Firebase Auth & `users/{uid}` (`role: customer`), masuk Beranda | Belum diuji | `[screenshot]` |
| **TC-02** | Login password salah | Isi email valid & password salah; tekan Masuk | Muncul pesan error yang jelas; tetap di layar Login | Belum diuji | `[screenshot]` |
| **TC-03** | Login Email/Password & Google Sign-In | Login dengan akun valid / tombol Masuk dengan Google | Masuk ke `MainNavigationScreen` (5 tab) | Belum diuji | `[screenshot]` |
| **TC-04** | Lupa password & Logout | Uji kirim reset email; lalu tekan Keluar di tab Saya | Email reset terkirim; logout kembali ke LoginScreen | Belum diuji | `[screenshot]` |
| **TC-05** | Filter merek & kategori | Di Beranda pilih merek (`Apple`/`Samsung`/`Xiaomi`) dan kategori (`Laptop`/`Tablet`) | Daftar produk terfilter sesuai pilihan secara *real-time* | Belum diuji | `[screenshot]` |
| **TC-06** | Pencarian produk | Ketik nama produk di kolom pencarian | Hanya produk yang cocok dengan kata kunci yang tampil | Belum diuji | `[screenshot]` |
| **TC-07** | Wishlist lokal SQLite (CRUD & offline) | Simpan produk, edit catatan, tutup & buka ulang app dalam mode offline, lalu hapus | Data wishlist & catatan tetap tersimpan saat offline dan terhapus saat dihapus | Belum diuji | `[screenshot]` |
| **TC-08** | Kelola Keranjang | Tambah produk + varian, ubah jumlah (`+`/`-`), hapus item | Subtotal dan badge tab Keranjang terbarui sesuai isi | Belum diuji | `[screenshot]` |
| **TC-09** | Ambil lokasi GPS (`Lokasi Saya`) | Di Checkout tekan `Lokasi Saya` (izin lokasi aktif) | Koordinat & teks alamat terisi otomatis | Belum diuji | `[screenshot]` |
| **TC-10** | Pinpoint Peta OpenStreetMap | Buka `Pinpoint di Peta`, geser peta/cari lokasi, konfirmasi | Titik koordinat & alamat tersimpan ke Checkout | Belum diuji | `[screenshot]` |
| **TC-11** | Checkout valid & stok berkurang | Pilih alamat & pengiriman, tekan `Buat Pesanan & Bayar (Midtrans)` | Order tersimpan di `orders`, keranjang kosong, stok produk di Firestore berkurang atomik | Belum diuji | `[screenshot]` |
| **TC-12** | Checkout stok kurang | Set stok produk = 1, coba checkout jumlah = 2 | Transaksi ditolak dengan pesan validasi; order tidak dibuat | Belum diuji | `[screenshot]` |
| **TC-13** | Pembayaran Midtrans Snap | Pilih metode bayar di WebView & selesaikan simulasi Sandbox | Redirect/konfirmasi berhasil; tombol kembali ke halaman Pesanan | Belum diuji | `[screenshot]` |
| **TC-14** | Sinkronisasi `Cek Status` Midtrans | Di tab Pesanan tekan `Cek Status` setelah *settlement* | Status berubah dari `Menunggu Pembayaran` ke `Diproses` | Belum diuji | `[screenshot]` |
| **TC-15** | Pembatalan pesanan & restore stok | Batalkan pesanan `Menunggu Pembayaran` | Status menjadi `Dibatalkan`, stok produk kembali tepat 1× (`stockRestored: true`) | Belum diuji | `[screenshot]` |
| **TC-16** | Admin • Kelola Pesanan | Login sebagai `admin`, ubah status `Diproses` → `Dikirim` → `Selesai` | Perubahan status tersimpan & langsung terlihat di akun pelanggan | Belum diuji | `[screenshot]` |
| **TC-17** | Admin • Kelola Stok (`+1/+5/+10` & dialog) | Login sebagai `admin`, cari produk, tekan `+5`, lalu `Atur Stok` mode `Atur Total (=)` | Stok bertambah/berubah sesuai input; badge warna stok menyesuaikan | Belum diuji | `[screenshot]` |
| **TC-18** | Mini-Game Survival Squad | Buka tab Game, tekan `Mulai Bertahan`, geser kiri-kanan / miringkan HP | Prajurit & zombie humanoid beranimasi, tembakan/gerbang/barel bekerja, skor & timer berjalan | Belum diuji | `[screenshot]` |
| **TC-19** | Kondisi *offline* / gagal koneksi | Matikan internet saat membuka Checkout / Cek Status Midtrans | Aplikasi tidak *crash* dan menampilkan pesan kegagalan yang jelas | Belum diuji | `[screenshot]` |
| **TC-20** | Navigasi 5 tab & konsistensi UI | Pindah antar semua tab Beranda–Keranjang–Pesanan–Game–Saya | State tab terjaga (`IndexedStack`), tidak ada overflow/error layout | Belum diuji | `[screenshot]` |

---

## 4. Format Catatan Bug

Gunakan tabel berikut untuk mencatat setiap temuan error selama pengujian manual:

| Kolom | Template / Contoh |
| :--- | :--- |
| **Bug ID** | `BUG-001` |
| **Gejala** | `[Contoh: Peta tidak menampilkan tile saat pertama dibuka]` |
| **Langkah Reproduksi** | `[Contoh: Buka Checkout -> tekan Pinpoint di Peta tanpa internet]` |
| **Hasil Ideal** | `[Contoh: Muncul pesan kesalahan jaringan yang jelas]` |
| **Hasil Aktual** | `[Isi sesuai pengamatan nyata]` |
| **Status Perbaikan** | `Open` / `Fixed` / `Retest` / `Closed` |

### Daftar Bug Aktual
| Bug ID | Gejala | Langkah Reproduksi | Hasil Ideal | Hasil Aktual | Status |
| :--- | :--- | :--- | :--- | :--- | :---: |
| `BUG-001` | `MIDTRANS_SERVER_KEY` sempat tersimpan di `.env.example` dan `DigistoreV2_api_key.txt` belum di-ignore | Cek `.env.example` & `.gitignore` | Repository tidak menyimpan kredensial asli | Placeholder sudah diterapkan di `.env.example` & `.gitignore` diperbarui (rotasi key di dashboard disarankan) | `Fixed` |

---

## 5. Kriteria Kesiapan Demo

- Seluruh alur utama (`TC-01` s/d `TC-20`) telah diuji secara langsung pada perangkat/emulator target.
- Tidak ada *bug* kritis yang masih berstatus `Open` pada alur utama.
- Keterbatasan yang belum ditangani (seperti pemindahan `MIDTRANS_SERVER_KEY` ke Cloud Functions untuk *production* dan pembatasan Firestore Rules admin) dicatat secara transparan pada laporan.
