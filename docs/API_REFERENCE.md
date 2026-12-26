# Dokumentasi API, Layanan Eksternal & Database — DigiStore

Dokumen ini melengkapi kriteria **Bab 6 (Integrasi API, Database, dan Layanan Eksternal)** pada Panduan Project Akhir Mobile Programming. Seluruh contoh kredensial telah **disanitasi**.

---

## 1. Ringkasan Sumber Data & Layanan Eksternal

| Layanan / Sumber Data | Protokol / SDK | Endpoint / Koleksi | Fungsi Utama |
| :--- | :--- | :--- | :--- |
| **Firebase Authentication** | Firebase SDK | Email/Password & Google Sign-In | Login, registrasi, reset password, stream sesi pengguna |
| **Cloud Firestore** | Firebase SDK | `users`, `brands`, `banners`, `products`, `orders`, `users/{uid}/cart`, `users/{uid}/addresses` | Penyimpanan data real-time, transaksi stok atomik, manajemen role & admin |
| **SQLite Lokal (`sqflite`)** | Local DB | `digistore_local.db` (tabel `wishlist`) | CRUD wishlist lokal yang cepat & tersedia secara offline |
| **Midtrans Snap API** | HTTPS REST (`POST`) | `https://app.sandbox.midtrans.com/snap/v1/transactions` | Membuat transaksi Snap dan mendapatkan `token` & `redirect_url` |
| **Midtrans Status API** | HTTPS REST (`GET`) | `https://api.sandbox.midtrans.com/v2/{order_id}/status` | Mengecek status pembayaran aktual transaksi |
| **OpenStreetMap Tiles** | HTTPS (`GET`) | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` | Menyajikan tile peta interaktif untuk fitur pinpoint alamat |
| **Geolocator & Geocoding** | Platform Channel | GPS perangkat & layanan geocoding (`id_ID`) | Mendapatkan koordinat GPS dan konversi koordinat ↔ teks alamat |
| **Local Notifications** | Android Notification | Channel `digistore_channel` | Menampilkan notifikasi transaksi/pesanan lokal (Android 13+ permission) |

---

## 2. Detail Endpoint REST API (Midtrans Sandbox)

### 2.1 Membuat Transaksi Snap
- **Method & URL**: `POST https://app.sandbox.midtrans.com/snap/v1/transactions`
  *(Production: `https://app.midtrans.com/snap/v1/transactions`)*
- **Autentikasi**: HTTP Basic Auth (`Authorization: Basic base64("<MIDTRANS_SERVER_KEY>:")`)
- **Headers**:
  ```http
  Accept: application/json
  Content-Type: application/json
  Authorization: Basic <BASE64_ENCODED_SERVER_KEY>
  ```
- **Contoh Request Body (Disanitasi)**:
  ```json
  {
    "transaction_details": {
      "order_id": "DGS-20261219-1234",
      "gross_amount": 30024000
    },
    "item_details": [
      {
        "id": "prod_macbook_pro_14",
        "price": 29999000,
        "quantity": 1,
        "name": "MacBook Pro 14\" M3 Pro 18GB/512GB"
      },
      {
        "id": "SHIPPING",
        "price": 25000,
        "quantity": 1,
        "name": "Kurir Ekspres"
      }
    ],
    "customer_details": {
      "first_name": "Budi Santoso",
      "email": "budi@example.com",
      "shipping_address": {
        "first_name": "Budi Santoso",
        "address": "Jl. Sudirman No. 1, Jakarta Pusat"
      }
    },
    "callbacks": {
      "finish": "https://digistore.app/payment/finish"
    }
  }
  ```
- **Contoh Response Sukses (`HTTP 201`)**:
  ```json
  {
    "token": "66e4fa55-xxxx-xxxx-xxxx-xxxxxxxxxxxx",
    "redirect_url": "https://app.sandbox.midtrans.com/snap/v4/redirection/66e4fa55-xxxx"
  }
  ```
- **Contoh Response Gagal (`HTTP 401 Unauthorized` / `HTTP 400 Bad Request`)**:
  ```json
  {
    "error_messages": [
      "Access denied due to unauthorized transaction, please check client or server key"
    ]
  }
  ```

### 2.2 Mengecek Status Pembayaran
- **Method & URL**: `GET https://api.sandbox.midtrans.com/v2/{order_id}/status`
  *(Production: `https://api.midtrans.com/v2/{order_id}/status`)*
- **Autentikasi**: HTTP Basic Auth (`Authorization: Basic base64("<MIDTRANS_SERVER_KEY>:")`)
- **Contoh Response Sukses (`HTTP 200`)**:
  ```json
  {
    "status_code": "200",
    "status_message": "Success, transaction is found",
    "order_id": "DGS-20261219-1234",
    "gross_amount": "30024000.00",
    "payment_type": "bank_transfer",
    "transaction_status": "settlement",
    "fraud_status": "accept"
  }
  ```
- **Contoh Response Belum Ada Metode Pembayaran (`HTTP 404`)**:
  Ditangani di `MidtransService.getTransactionStatus()` dengan mengembalikan status lokal `'pending'` dan pesan `"Menunggu pemilihan metode pembayaran."`.

### 2.3 Pemetaan Status Midtrans → Status Pesanan DigiStore
Sumber implementasi: [midtrans_service.dart](../lib/features/checkout/data/midtrans_service.dart).

| `transaction_status` | `fraud_status` | Status Pesanan DigiStore |
| :--- | :--- | :--- |
| `capture` | `accept` (atau selain `challenge`) | `Diproses` |
| `capture` | `challenge` | `Menunggu Pembayaran` |
| `settlement` | - | `Diproses` |
| `pending` | - | `Menunggu Pembayaran` |
| `deny` / `cancel` / `expire` | - | `Dibatalkan` *(memicu pengembalian stok atomik)* |

---

## 3. Penanganan Error & Keamanan

- **Input tidak valid**: Validasi dilakukan sebelum request dikirim (mis. jumlah stok harus > 0 pada `addProductStock`, minimal 0 pada `setProductStock`, pengecekan `MidtransConfig.isConfigured`).
- **Kredensial**: File `.env` dan `*_api_key.txt` dikecualikan lewat `.gitignore`; `.env.example` hanya berisi placeholder.
- **Konsistensi Transaksi**: Pengurangan stok saat checkout dan pengembalian stok saat pesanan `Dibatalkan` dijalankan di dalam `firestore.runTransaction()` (seluruh operasi baca dilakukan sebelum operasi tulis). Flag `stockRestored` mencegah pengembalian stok ganda.
- **Rekomendasi Production**: Pindahkan `MIDTRANS_SERVER_KEY` dan pemanggilan Snap/Status API ke **Firebase Cloud Functions + Secret Manager** beserta webhook verifikasi `signature_key` SHA-512, serta batasi write `products` dan `orders` di Firestore Security Rules khusus `role == 'admin'`.

---

## 4. Skema Database

### 4.1 Cloud Firestore
1. **`users/{uid}`**
   - `uid` (`string`), `name` (`string`), `email` (`string`), `phone` (`string`), `address` (`string`), `latitude` (`number?`), `longitude` (`number?`), `photo` (`bytes?`), `role` (`"customer" | "admin"`), `createdAt` (`Timestamp`)
   - Subkoleksi **`users/{uid}/cart/{cartItemId}`**: item keranjang belanja pengguna.
   - Subkoleksi **`users/{uid}/addresses/{addressId}`**: `label`, `recipientName`, `phone`, `fullAddress`, `latitude`, `longitude`, `isDefault`.
2. **`brands/{brandId}`**
   - Data merek resmi (Apple, Samsung, Xiaomi) dengan `orderIndex`.
3. **`banners/{bannerId}`**
   - Data Hero Banner Carousel dengan `isActive` dan `orderIndex`.
4. **`products/{productId}`**
   - `name`, `brandId`, `category`, `price`, `discountPrice?`, `stock`, `images[]`, `variants[]`, `description`, `isFeatured`.
5. **`orders/{orderId}`**
   - `orderNumber`, `userId`, `items[]`, `shippingMethod`, `shippingAddress`, `latitude?`, `longitude?`, `totalAmount`, `status`, `paymentUrl?`, `paymentMethod?`, `midtransTransactionStatus?`, `stockRestored` (`bool`), `createdAt` (`Timestamp`).

### 4.2 SQLite Lokal (`digistore_local.db`)
Tabel `wishlist`:
```sql
CREATE TABLE wishlist (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  productId TEXT UNIQUE NOT NULL,
  productName TEXT NOT NULL,
  brandId TEXT NOT NULL,
  price INTEGER NOT NULL,
  imageUrl TEXT NOT NULL,
  note TEXT NOT NULL,
  createdAt TEXT NOT NULL
);
```

---

## 5. Lampiran Bukti Uji API (Postman / curl)
> Tempelkan tangkapan layar hasil pengujian endpoint `POST /snap/v1/transactions` dan `GET /v2/{order_id}/status` menggunakan Postman (atau curl) di bawah ini sebelum pengumpulan laporan akhir.

- `[Screenshot: Hasil POST /snap/v1/transactions di Postman - HTTP 201]`
- `[Screenshot: Hasil GET /v2/{order_id}/status di Postman - HTTP 200]`
