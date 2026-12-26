# Dokumentasi API, Database, & Keamanan — DigiStore

Dokumen ini merinci seluruh sumber data *cloud* (Firebase), penyimpanan lokal (SQLite), endpoint REST API pihak ketiga (Midtrans Sandbox & OpenStreetMap), contoh payload JSON tersanitasi, serta panduan keamanan untuk aplikasi **DigiStore**.

---

## 1. Ringkasan Sumber Data & Layanan Eksternal

| Layanan / Sumber Data | Protokol / SDK | Endpoint / Koleksi | Fungsi Utama |
| :--- | :--- | :--- | :--- |
| **Firebase Authentication** | Firebase SDK | Email/Password & Google Sign-In | Login, registrasi, reset password, dan stream status sesi pengguna. |
| **Cloud Firestore** | Firebase SDK | `users`, `users/{uid}/cart`, `users/{uid}/addresses`, `brands`, `banners`, `products`, `orders` | Penyimpanan profil, role, keranjang, alamat, katalog, dan pesanan secara *real-time*. |
| **SQLite Lokal** | `sqflite` | `digistore_local.db` → tabel `wishlist` | Penyimpanan daftar *wishlist* & catatan pribadi secara offline. |
| **Midtrans Snap API** | HTTPS REST (`POST`) | `https://app.sandbox.midtrans.com/snap/v1/transactions` | Membuat transaksi Snap dan memperoleh `token` serta `redirect_url`. |
| **Midtrans Status API** | HTTPS REST (`GET`) | `https://api.sandbox.midtrans.com/v2/{order_id}/status` | Memeriksa status pembayaran aktual (`settlement`, `capture`, `pending`, dll.). |
| **OpenStreetMap Tile** | HTTPS (`GET`) | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` | Menyajikan *tile* peta interaktif pada `AddressMapPickerScreen`. |
| **Location & Geocoding** | Platform Channel | `geolocator` & `geocoding` | Mengambil koordinat GPS & konversi koordinat ↔ teks alamat. |
| **Local Notifications** | Platform Channel | `flutter_local_notifications` | Menampilkan notifikasi lokal transaksi/status di perangkat Android. |
| **Gyroscope Sensor** | Platform Channel | `sensors_plus` | Kontrol gerak kiri-kanan pasukan pada mini-game. |

---

## 2. Skema Database

### 2.1 Cloud Firestore Collections

```mermaid
erDiagram
    USERS ||--o{ CART : "has"
    USERS ||--o{ ADDRESSES : "saves"
    USERS ||--o{ ORDERS : "places"
    BRANDS ||--o{ PRODUCTS : "owns"
    PRODUCTS ||--o{ CART : "referenced by"
```

1. **`users/{uid}`**
   - `uid` (`string`) — Firebase Auth UID
   - `name` (`string`)
   - `email` (`string`)
   - `phone` (`string`)
   - `address` (`string`)
   - `role` (`string`) — `'customer'` (default) atau `'admin'`
   - `photo` (`bytes?`) — foto profil, maksimal 500 KB
   - `createdAt` (`timestamp`)
2. **`users/{uid}/cart/{cartItemId}`**
   - `productId` (`string`), `productName` (`string`), `variant` (`string`), `price` (`int`), `quantity` (`int`), `imageUrl` (`string`)
3. **`users/{uid}/addresses/{addressId}`**
   - `label` (`string`), `recipientName` (`string`), `phone` (`string`), `fullAddress` (`string`), `latitude` (`double?`), `longitude` (`double?`), `isDefault` (`bool`)
4. **`brands/{brandId}`**
   - `name` (`string`), `logoUrl` (`string`), `orderIndex` (`int`)
5. **`banners/{bannerId}`**
   - `title` (`string`), `imageUrl` (`string`), `targetBrandId` (`string`), `isActive` (`bool`), `orderIndex` (`int`)
6. **`products/{productId}`**
   - `name` (`string`), `brandId` (`string`), `category` (`string`: `Smartphone` / `Tablet` / `Laptop`)
   - `price` (`int`), `discountPrice` (`int?`), `stock` (`int`)
   - `images` (`string[]`), `variants` (`string[]`), `description` (`string`), `isFeatured` (`bool`)
7. **`orders/{orderId}`**
   - `orderNumber` (`string`, contoh: `DGS-20261207-1234`)
   - `userId` (`string`)
   - `items` (`array<CartItemMap>`)
   - `shippingMethod` (`string`: `Kurir Ekspres` / `Ambil di Gerai`)
   - `shippingAddress` (`string`), `latitude` (`double?`), `longitude` (`double?`)
   - `totalAmount` (`int`)
   - `status` (`string`: `Menunggu Pembayaran`, `Diproses`, `Dikirim`, `Selesai`, `Dibatalkan`)
   - `paymentUrl` (`string?`), `paymentMethod` (`string?`), `midtransTransactionStatus` (`string?`)
   - `stockRestored` (`bool`) — penanda atomik agar pengembalian stok tidak dijalankan dua kali
   - `createdAt` (`timestamp`)

### 2.2 SQLite Lokal (`digistore_local.db`)

Tabel `wishlist` (dikelola oleh `lib/core/database/local_database_service.dart`):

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

## 3. Dokumentasi Endpoint REST API (Midtrans Sandbox)

> Seluruh contoh key dan token di bawah ini telah **disanitasi**.

### 3.1 Buat Transaksi Snap

- **Method & URL:** `POST https://app.sandbox.midtrans.com/snap/v1/transactions`
- **Autentikasi:** HTTP Basic Auth — `Authorization: Basic base64("<MIDTRANS_SERVER_KEY>:")`
- **Headers:**
  - `Accept: application/json`
  - `Content-Type: application/json`

**Contoh Request JSON:**
```json
{
  "transaction_details": {
    "order_id": "DGS-20261219-1001",
    "gross_amount": 18025000
  },
  "item_details": [
    {
      "id": "iphone-16-pro",
      "price": 18000000,
      "quantity": 1,
      "name": "iPhone 16 Pro 256GB"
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
      "address": "Jl. Sudirman No. 1, Jakarta"
    }
  },
  "callbacks": {
    "finish": "https://digistore.app/payment/finish"
  }
}
```

**Contoh Response `201 Created`:**
```json
{
  "token": "66e4fa55-xxxx-xxxx-xxxx-xxxxxxxxxxxx",
  "redirect_url": "https://app.sandbox.midtrans.com/snap/v2/vtweb/66e4fa55-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
}
```

**Contoh Response Error `401 Unauthorized`:**
```json
{
  "error_messages": ["Access denied due to unauthorized transaction, please check client or server key"]
}
```

---

### 3.2 Cek Status Transaksi

- **Method & URL:** `GET https://api.sandbox.midtrans.com/v2/{order_id}/status`
- **Autentikasi:** HTTP Basic Auth — `Authorization: Basic base64("<MIDTRANS_SERVER_KEY>:")`
- **Headers:** `Accept: application/json`

**Contoh Response `200 OK` (Settlement):**
```json
{
  "status_code": "200",
  "status_message": "Success, transaction is found",
  "order_id": "DGS-20261219-1001",
  "gross_amount": "18025000.00",
  "payment_type": "bank_transfer",
  "transaction_status": "settlement",
  "fraud_status": "accept"
}
```

**Contoh Response `404 Not Found` (pengguna belum memilih metode pembayaran di Snap):**
```json
{
  "status_code": "404",
  "status_message": "Transaction doesn't exist."
}
```
> Di dalam aplikasi (`MidtransService.getTransactionStatus`), HTTP `404` dipetakan secara aman ke status `'pending'` dengan pesan *"Menunggu pemilihan metode pembayaran."*

### 3.3 Pemetaan Status Midtrans → Status Pesanan DigiStore

| `transaction_status` | `fraud_status` | Status Pesanan DigiStore |
| :--- | :--- | :--- |
| `settlement` | — | `Diproses` |
| `capture` | selain `challenge` | `Diproses` |
| `capture` | `challenge` | `Menunggu Pembayaran` |
| `pending` | — | `Menunggu Pembayaran` |
| `deny`, `cancel`, `expire` | — | `Dibatalkan` *(memicu pengembalian stok atomik)* |

---

## 4. Bukti Pengujian API

`[Tempelkan screenshot hasil uji POST /snap/v1/transactions dan GET /v2/{order_id}/status menggunakan Postman atau curl di sini, dengan header Authorization disensor.]`

---

## 5. Keamanan & Konsistensi Data

1. **Perlindungan Kredensial:** File `.env`, `DigistoreV2_api_key.txt`, `*_api_key.txt`, dan `firebase-debug.log` telah didaftarkan di `.gitignore`, dan `.env.example` hanya berisi placeholder.
2. **Rekomendasi Arsitektur Production:** Pada implementasi *production*, pindahkan pemanggilan Midtrans Snap API yang memerlukan `MIDTRANS_SERVER_KEY` ke **Firebase Cloud Functions v2 + Secret Manager** (beserta endpoint *webhook* verifikasi `signature_key` SHA-512), lalu hapus `.env` dari `assets:` di `pubspec.yaml`.
3. **Konsistensi Stok Atomik:** Pembuatan pesanan dan pengembalian stok saat pembatalan dijalankan di dalam `FirebaseFirestore.runTransaction` dengan seluruh operasi `get()` dieksekusi sebelum operasi `update()/set()`. Penambahan stok admin menggunakan `FieldValue.increment(amount)`.
4. **Rekomendasi Firestore Security Rules:**
   - Koleksi `users/{uid}`: pengguna hanya boleh membaca/mengubah profil miliknya sendiri dan **tidak boleh** mengubah field `role` sendiri.
   - Koleksi `products/{productId}`: publik/authenticated boleh membaca (`read`); hanya user dengan `role == 'admin'` yang boleh mengubah data produk/stok secara langsung (kecuali pengurangan stok saat transaksi checkout valid atau melalui Cloud Functions).
   - Koleksi `orders/{orderId}`: pemilik (`userId == request.auth.uid`) dapat membaca & membuat pesanannya; `admin` dapat membaca dan memperbarui status semua pesanan.
