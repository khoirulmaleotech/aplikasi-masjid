# Design Document — Backend Aplikasi Masjid Saifillah

Dokumen ini menjelaskan arsitektur teknis, struktur kode, model data MongoDB, kontrak API, dan palet warna UI untuk `masjid-saifillah-api`.

---

## 1. Arsitektur Sistem

```mermaid
flowchart LR
  Client["Flutter App (Mobile / Web)"] -->|REST JSON + JWT| Express["Express Server (server.js)"]
  AdminUI["Web Admin (/admin)"] -->|REST JSON + JWT| Express

  subgraph Backend["backend/src"]
    Express --> AuthMW["auth.js (JWT & Role Guard)"]
    Express --> Routes["routes/ (auth, content, infaq, shop, admin)"]
    Routes --> Payments["payments.js & notify.js"]
    Routes --> DB["db.js (In-Memory + Sync Queue)"]
  end

  DB -->|Fallback / Backup| JsonFile["data/db.json"]
  DB -->|Sync Otomatis| Mongo["MongoDB Atlas (masjid_saifillah)"]
```

---

## 2. Penyimpanan Data & Koleksi MongoDB

Saat `MONGODB_URI` disetel di `.env`, `db.init()` memuat seluruh koleksi dari database **`masjid_saifillah`** ke memori saat server startup. Jika MongoDB masih kosong, data awal otomatis di-seed dari `db.json` atau `seed.js`. Setiap pemanggilan `db.save()` menulis `db.json` dan menjalankan antrean sinkronisasi (`syncChain`) ke MongoDB secara berurutan.

Koleksi di MongoDB (`masjid_saifillah`):
- `app_meta` (singleton `_id: 'singleton'`): `counters`, `settings`, `_campaignId`
- `users`, `otps`, `categories`, `campaigns`, `kajian`, `reminders`, `kegiatan`, `cashEntries`, `cameras`, `donations`, `recurring`, `payments`, `merchants`, `products`, `orders`, `faq`, `notifications`

---

## 3. Palet Warna UI (`/admin`)

Panel web `/admin` (`backend/admin/index.html`) menyelaraskan warna dengan design token aplikasi Flutter (`mobile/lib/theme/tokens.dart`):

| Token | Hex | Kegunaan |
| :--- | :--- | :--- |
| `brand` | `#0F6A96` | Tombol utama, focus ring, aksen aktif |
| `brandDeep` | `#0A4A69` | Header bar, item navigasi aktif |
| `surface` | `#FFFFFF` | Kartu, tabel, modal, sidebar |
| `surfaceRaised` | `#F6EFE4` | Latar belakang halaman & header tabel |
| `sand` | `#E9D9C4` | Highlight hover navigasi & badge |
| `ink` | `#2E1F14` | Teks utama |
| `inkMuted` | `#6B5444` | Teks sekunder, label kolom |
| `border` | `#DCCCB7` | Garis pemisah kartu, input, tabel |
| `brown` | `#7B4A2B` | Aksen sekunder |
| `error` | `#B3261E` | Tombol hapus & pesan error |
