# Aplikasi Masjid Saifillah, Cluster Sevilla BSD

Implementasi dari desain "Aplikasi Masjid Saifillah" (30 layar) dengan design system "Masjid Saifillah".

- `mobile/` Flutter 3.50 (iOS, Android, web), satu basis kode
- `backend/` REST API Node.js + Express (JWT, penyimpanan JSON)

## Menjalankan

### 1. Backend
```bash
cd backend
npm install
npm start            # http://localhost:3000
npm test             # 6 tes integrasi
```
Database dibuat otomatis saat pertama jalan (`backend/data/db.json`). `npm run seed` mengembalikannya ke data awal.
Salin `.env.example` ke `.env` dan isi nilainya sebelum production.

Akun contoh (hanya dibuat saat `NODE_ENV` bukan production, lihat `backend/src/seed.js`):

| Peran | Nomor | Kata sandi |
|---|---|---|
| Jamaah | 081234567890 | demo1234 |
| Merchant (Toko Wikron) | 081211112222 | demo1234 |
| Admin DKM | 081200000000 | `ADMIN_PASSWORD` (default dev: admin12345) |

Kode OTP di mode development dicetak di log server dan ditampilkan di layar verifikasi (belum ada gateway WhatsApp).

### 2. App Flutter
```bash
cd mobile
flutter pub get
flutter run -d chrome                 # web
flutter run -d "iPhone 16"            # iOS simulator
flutter run -d emulator-5554          # Android emulator (otomatis memakai 10.0.2.2:3000)
```
Alamat API otomatis: web `http://localhost:3000/api`, Android emulator `http://10.0.2.2:3000/api`, iOS simulator `http://localhost:3000/api`.
Untuk perangkat fisik atau server lain: `--dart-define=API_BASE_URL=https://domain-anda/api`.

### 3. Web satu server
```bash
cd mobile && flutter build web --release
cd ../backend && npm start     # API + web di http://localhost:3000
```

### Build rilis
```bash
flutter build apk --release --dart-define=API_BASE_URL=https://domain-anda/api
flutter build ios --release --dart-define=API_BASE_URL=https://domain-anda/api   # perlu akun Apple Developer
```
Rilis Android memakai https; HTTP biasa hanya diizinkan di build debug.

## Fitur
Masuk/daftar + verifikasi OTP, beranda (waktu sholat dihitung lokal metode Kemenag, infaq pilihan, kajian terdekat), jadwal kajian + pengingat, infaq (6 keperluan, QRIS/VA/transfer, kuitansi PDF, riwayat, infaq rutin), zakat fitrah/mal + fidyah, Toko Jamaah (katalog, keranjang, checkout, pelacakan pesanan), merchant (produk + foto, pesanan, saldo), laporan kas (+PDF), CCTV, arah kiblat (kompas sensor), kegiatan & pengumuman, notifikasi, pengaturan (tema gelap), pusat bantuan.

## DOKU Checkout

Pembayaran QRIS dapat memakai DOKU Checkout. Salin `backend/.env.example` ke `backend/.env`, isi `DOKU_CLIENT_ID` dan `DOKU_SECRET_KEY` dari DOKU Back Office, lalu set `PAYMENT_PROVIDER=doku`. Gunakan `DOKU_ENV=sandbox` untuk uji coba dan `DOKU_ENV=production` hanya setelah uji sandbox berhasil. Virtual Account tidak ditawarkan saat mode DOKU karena belum aktif untuk akun ini. Transfer manual (`tf`) tetap dikonfirmasi pengurus DKM.

Atur Notification URL DOKU Back Office ke `https://domain-api-anda/api/payments/doku/notifications`. URL tersebut harus dapat diakses DOKU melalui HTTPS. Hanya notifikasi bertanda tangan valid dengan invoice dan nominal yang cocok yang akan menandai transaksi lunas. Redirect dari halaman DOKU tidak menandai transaksi lunas. Tanpa kredensial, gunakan `PAYMENT_PROVIDER=mock` untuk pengembangan lokal.

## Yang belum lengkap (perlu keputusan/akses dari pengurus)
- **OTP WhatsApp**: `issueOtp()` di `backend/src/routes/auth.js` belum mengirim pesan.
- **Notifikasi push/lokal** (adzan, pengingat kajian): preferensi tersimpan di server, penjadwalan notifikasi di perangkat belum dibuat.
- **Infaq rutin** tersimpan sebagai aturan, belum ada penagih terjadwal.
- **CCTV**: backend menerima `streamUrl` per kamera (snapshot JPEG yang di-refresh); stream RTSP perlu dikonversi ke HLS/snapshot.
- **Admin**: API untuk kajian, kegiatan, dan catatan kas ada (peran `admin`), antarmuka admin belum ada.
- **Basis data** JSON cukup untuk satu masjid; ganti `backend/src/db.js` bila perlu skala lebih besar.
- Logo hanya tersedia 225 px, jadi ikon aplikasi tampak kurang tajam. Minta berkas vektor/1024 px lalu jalankan `flutter pub run flutter_launcher_icons`.
- `mobile/pubspec.yaml` menyematkan `shared_preferences_foundation 2.5.4` karena Xcode 16.2 belum bisa mengompilasi 2.6.x. Hapus override setelah Xcode ≥ 16.3.
# masjid-app
# aplikasi-masjid
