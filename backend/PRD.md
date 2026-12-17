# Product Requirements Document (PRD) — Backend Aplikasi Masjid Saifillah

**Produk:** Masjid Saifillah API (`masjid-saifillah-api`)  
**Cakupan:** Masjid Saifillah, Cluster Sevilla BSD  
**Stack:** Node.js (`>=18`), Express 4, MongoDB Atlas + JSON lokal (`db.json`)

---

## 1. Latar Belakang & Tujuan
Backend ini menyediakan REST API dan panel administrasi web untuk mendukung ekosistem digital Masjid Saifillah bagi warga/jamaah Cluster Sevilla BSD. Tujuan utamanya adalah:
- Memudahkan jamaah mengakses jadwal kajian, pengumuman kegiatan, laporan kas transparan, dan live CCTV masjid.
- Memfasilitasi penyaluran infaq, program pembangunan, zakat/fidyah, dan infaq rutin secara digital beserta kuitansi otomatis.
- Memberdayakan UMKM warga melalui fitur **Toko Jamaah** (katalog produk, keranjang, checkout dengan opsi pembulatan infaq, dan manajemen pesanan merchant).
- Memberikan kontrol operasional bagi pengurus DKM melalui akun admin dan panel web `/admin`.

---

## 2. Pengguna & Hak Akses (Roles)

| Role | Deskripsi | Hak Akses Utama |
| :--- | :--- | :--- |
| **Tamu (Guest)** | Pengguna belum login | Lihat info masjid, kajian, kegiatan, laporan kas, FAQ, kategori/program infaq, kalkulator zakat, katalog toko. |
| **Jamaah** | Warga/jamaah terverifikasi OTP | Semua akses Tamu + pengingat kajian, lihat CCTV, donasi/infaq + riwayat + kuitansi, infaq rutin, notifikasi, belanja Toko Jamaah, daftar menjadi Merchant. |
| **Merchant** | Jamaah yang membuka toko | Semua akses Jamaah + kelola profil toko (buka/tutup), CRUD produk, upload foto produk, terima/tolak/proses pesanan. |
| **Admin (Pengurus DKM)** | Pengurus resmi masjid | Semua akses + tambah kajian, tambah kegiatan/pengumuman, catat kas masuk/keluar, konfirmasi pembayaran manual, akses penuh `/admin`. |

---

## 3. Kebutuhan Fungsional

### 3.1 Autentikasi & Profil (`/api/auth/*`)
- **Registrasi**: Nama, nomor WhatsApp (`62...`), kata sandi (min. 8 karakter), blok rumah, persetujuan S&K, opsi daftar sekaligus buka toko (`merchant`).
- **Verifikasi OTP**: Kode OTP 6 digit berlaku 5 menit, maksimal 5 percobaan salah sebelum terkunci. Di mode `development`, `devCode` dikembalikan untuk mempermudah pengujian; di `production` dikirim lewat gateway eksternal.
- **Login & Token**: Login menggunakan nomor HP/email + kata sandi, menghasilkan JWT berlaku 30 hari. Akun belum terverifikasi diarahkan untuk verifikasi OTP terlebih dahulu.
- **Profil & Preferensi**: Ubah nama, blok, kata sandi, serta toggle notifikasi (`adzan`, `kajian`, `pesanan`, `dark`).

### 3.2 Informasi Masjid, Kajian & Kegiatan
- **Konfigurasi Publik**: Data masjid (nama, area, koordinat, WhatsApp) dan status `paymentMock`.
- **Kajian**: Daftar kajian mendatang (filter kategori & tanggal), detail kajian, dan toggle pengingat pribadi (`remind`). Admin dapat menambah kajian baru.
- **Kegiatan & Pengumuman**: Filter tipe (`pengumuman`, `dkm`, `rt`), pinned announcement. Penambahan `pengumuman` oleh admin otomatis membuat notifikasi broadcast ke jamaah.
- **CCTV & Bantuan**: Daftar kamera CCTV aktif (khusus user login) serta FAQ dan kontak WhatsApp DKM.

### 3.3 Infaq, Program, Zakat & Laporan Kas
- **Kategori & Campaign**: Daftar keperluan infaq (umum, pembangunan, operasional, yatim, pendidikan, wakaf, dll.) dan program unggulan (*featured campaign*) dengan target & progres dana.
- **Kalkulator Zakat**: Menyediakan parameter konfigurasi (fitrah per orang, beras kg, fidyah per hari, harga emas/gram, nisab).
- **Transaksi Donasi & Kuitansi**: Membuat donasi (`Rp 1.000` – `Rp 1.000.000.000`), menghasilkan referensi pembayaran, lalu saat lunas otomatis menerbitkan nomor kuitansi (`INF-YYYY-XXXXXX`), menambah progres campaign, dan mengirim notifikasi ke donatur.
- **Infaq Rutin**: Aturan infaq berjadwal (`jumat` / `bulanan`) per user.
- **Laporan Kas Transparan**: Saldo kas (`cashOpeningBalance` + total masuk - total keluar) serta rincian kas masuk/keluar per bulan (`YYYY-MM`).

### 3.4 Toko Jamaah (UMKM)
- **Katalog Publik**: Filter produk aktif dari toko yang sedang buka berdasarkan kategori, merchant, atau kata kunci.
- **Checkout & Pembulatan Infaq**: Mendukung keranjang multi-merchant, pilihan ambil di masjid atau antar (`DELIVERY_FEE = 5000`), pengurangan stok otomatis, dan opsi pembulatan total ke kelipatan `5.000` yang otomatis dicatat sebagai donasi Infaq Umum saat lunas.
- **Kedaluwarsa Pesanan**: Pesanan `pending_payment` lebih dari 30 menit otomatis dibatalkan dan stok dikembalikan.
- **Alur Merchant**: `paid` → `preparing` (accept) → `ready` → `done` (selesai oleh pembeli/merchant), atau `rejected`.

### 3.5 Panel Administrasi Web (`/admin`)
- Antarmuka web bergaya Django Admin untuk pengurus DKM mengelola seluruh koleksi data (`users`, `categories`, `campaigns`, `kajian`, `kegiatan`, `cashEntries`, `donations`, `payments`, `merchants`, `products`, `orders`, `cameras`, `faq`, `notifications`, `settings`, `counters`).

---

## 4. Kebutuhan Non-Fungsional
- **Keamanan**: Password & OTP di-hash menggunakan `bcryptjs`, autentikasi memakai JWT (`jsonwebtoken`), rate limiter pada endpoint auth, validasi kepemilikan data per user/merchant, dan proteksi header `X-Content-Type-Options: nosniff`.
- **Penyimpanan**: Hybrid JSON lokal (`backend/data/db.json`) yang tersinkronisasi otomatis ke **MongoDB Atlas** (`masjid_saifillah`) tanpa mengubah kontrak API.
- **Deployment**: Dapat menyajikan API sekaligus build web Flutter (`mobile/build/web`) dari satu server Express yang sama.
