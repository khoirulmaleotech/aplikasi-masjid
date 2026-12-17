const bcrypt = require('bcryptjs');
const { uid, now } = require('./util');

const day = (offset, h = 0, m = 0) => {
  const d = new Date();
  d.setDate(d.getDate() + offset);
  d.setHours(h, m, 0, 0);
  return d.toISOString();
};

function build() {
  const isProd = process.env.NODE_ENV === 'production';
  const adminPass = process.env.ADMIN_PASSWORD || (isProd ? null : 'admin12345');
  if (!adminPass) throw new Error('ADMIN_PASSWORD wajib diisi di production saat membuat database pertama kali');

  const users = [{
    id: uid(), username: 'admin', name: 'Pengurus DKM', phone: '6281200000000', email: null, block: '',
    role: 'admin', verified: true, passwordHash: bcrypt.hashSync(adminPass, 10),
    settings: { adzan: true, kajian: true, pesanan: true, dark: false }, createdAt: now(),
  }];
  // Akun contoh hanya untuk development
  let demo = null;
  let merchantUser = null;
  if (!isProd) {
    demo = {
      id: uid(), name: 'Jamaah Demo', phone: '6281234567890', email: null, block: 'A-12',
      role: 'jamaah', verified: true, passwordHash: bcrypt.hashSync('demo1234', 10),
      settings: { adzan: true, kajian: true, pesanan: true, dark: false }, createdAt: now(),
    };
    merchantUser = {
      id: uid(), name: 'Wikron', phone: '6281211112222', email: null, block: 'B-07',
      role: 'jamaah', verified: true, passwordHash: bcrypt.hashSync('demo1234', 10),
      settings: { adzan: true, kajian: true, pesanan: true, dark: false }, createdAt: now(),
    };
    users.push(demo, merchantUser);
  }

  const categories = [
    { id: 'umum', name: 'Infaq Umum', desc: 'Untuk kebutuhan masjid sehari-hari', icon: 'mosque' },
    { id: 'pembangunan', name: 'Pembangunan & Renovasi', desc: 'Tempat wudhu akhwat, perluasan serambi', icon: 'build' },
    { id: 'operasional', name: 'Operasional & Kebersihan', desc: 'Listrik, air, petugas kebersihan', icon: 'bolt' },
    { id: 'yatim', name: 'Anak Yatim & Dhuafa', desc: 'Santunan bulanan untuk warga Sevilla', icon: 'family' },
    { id: 'pendidikan', name: 'Pendidikan & Kajian', desc: 'TPA, kajian rutin, buku', icon: 'book' },
    { id: 'wakaf', name: "Wakaf Al-Qur'an", desc: 'Mushaf untuk jamaah dan TPA', icon: 'quran' },
    { id: 'jumat', name: "Infaq Jum'at Berkah", desc: "Infaq rutin tiap Jum'at", icon: 'star', hidden: true },
    { id: 'zakat', name: 'Zakat & Fidyah', desc: 'Disalurkan oleh amil masjid', icon: 'zakat', hidden: true },
  ];

  const campaignId = uid();
  const campaigns = [{
    id: campaignId, title: 'Pembangunan Tempat Wudhu Akhwat', categoryId: 'pembangunan',
    target: 50000000, collected: 34200000, deadline: day(12), featured: true, active: true,
  }];

  const kajian = [
    { title: "Kajian Tahsin Al-Qur'an", speaker: 'Ustadzah [Nama Pemateri]', place: 'Serambi akhwat', category: 'Tahsin', slot: "Ba'da Subuh", off: 0, h: 4, m: 45 },
    { title: "Kajian Tafsir Juz 'Amma", speaker: 'Ustadz [Nama Pemateri]', place: 'Ruang utama', category: 'Tafsir', slot: "Ba'da Maghrib", off: 0, h: 18, m: 15, live: true },
    { title: 'Parenting Islami untuk Ayah', speaker: 'Ustadz [Nama Pemateri]', place: 'Aula lantai 2', category: 'Keluarga', slot: "Ba'da Isya", off: 0, h: 19, m: 30 },
    { title: 'Fiqih Sholat Praktis', speaker: 'Ustadz [Nama Pemateri]', place: 'Ruang utama', category: 'Fiqih', slot: "Ba'da Maghrib", off: 1, h: 18, m: 15 },
    { title: 'Kajian Remaja Masjid', speaker: 'Ustadz [Nama Pemateri]', place: 'Aula lantai 2', category: 'Anak & Remaja', slot: "Ba'da Isya", off: 2, h: 19, m: 30 },
    { title: 'Kajian Tafsir Ba\'da Maghrib', speaker: 'Ustadz [Nama Pemateri]', place: 'Aula utama Masjid Saifillah', category: 'Tafsir', slot: "Ba'da Maghrib", off: 3, h: 18, m: 15, live: true },
    { title: 'Fiqih Keluarga', speaker: 'Ustadz [Nama Pemateri]', place: 'Ruang utama', category: 'Keluarga', slot: "Ba'da Isya", off: 4, h: 19, m: 30 },
  ].map((k) => ({
    id: uid(), title: k.title, speaker: k.speaker, place: k.place, category: k.category, slot: k.slot,
    startsAt: day(k.off, k.h, k.m), live: !!k.live,
    summary: '[Ringkasan tema kajian pekan ini, terbuka untuk jamaah putra dan putri.]',
    posterUrl: null,
  }));

  const kegiatan = [
    { type: 'pengumuman', pinned: true, title: "Sholat Jum'at dimajukan pukul 11.45", body: 'Mulai pekan ini, adzan pertama pukul 11.30 WIB. Mohon jamaah hadir lebih awal.', at: day(0, 7), place: '' },
    { type: 'rt', title: 'Kerja bakti cluster', at: day(1, 7), place: 'Halaman masjid' },
    { type: 'dkm', title: 'Santunan anak yatim', at: day(5, 8), place: 'Serambi masjid' },
    { type: 'dkm', title: 'Rapat pengurus DKM', at: day(6, 20), place: 'Ruang DKM' },
    { type: 'rt', title: 'Senam sehat warga', at: day(7, 6), place: 'Lapangan cluster' },
  ].map((k) => ({ id: uid(), body: '', ...k }));

  const cashEntries = [
    { type: 'in', title: "Infaq Jum'at Berkah", note: '214 donatur', amount: 3420000, at: day(-3) },
    { type: 'in', title: 'Pembangunan Tempat Wudhu', note: '31 donatur', amount: 6150000, at: day(-4) },
    { type: 'in', title: 'Infaq Umum (QRIS)', note: '58 donatur', amount: 2075000, at: day(-5) },
    { type: 'in', title: 'Santunan Anak Yatim', note: '12 donatur', amount: 1800000, at: day(-6) },
    { type: 'out', title: 'Listrik & air', note: 'Operasional', amount: 2400000, at: day(-7) },
    { type: 'out', title: 'Kebersihan & petugas', note: 'Operasional', amount: 3100000, at: day(-9) },
  ].map((c) => ({ id: uid(), ...c }));

  const cameras = [
    { name: 'Halaman depan', status: 'live' }, { name: 'Area parkir', status: 'live' },
    { name: 'Serambi', status: 'live' }, { name: 'Ruang utama', status: 'live' },
  ].map((c) => ({ id: uid(), streamUrl: null, ...c }));

  const merchants = [];
  const products = [];
  if (merchantUser) {
    const mk = (name, userId, block) => {
      const m = { id: uid(), userId, name, block, open: true, createdAt: now() };
      merchants.push(m);
      return m;
    };
    const wikron = mk('Toko Wikron', merchantUser.id, 'B-07');
    const abbasy = mk('Abbasy Mart', null, 'C-03');
    const sultan = mk('Sultan', null, 'D-15');
    const kopi = mk('Kitakopinya', null, 'A-02');
    const P = (m, name, price, category, stock = 20) => products.push({
      id: uid(), merchantId: m.id, name, price, category, stock, active: true, imageUrl: null,
      description: '[Deskripsi produk dari merchant: asal, ukuran kemasan, masa simpan.]',
      pickup: { masjid: true, antar: true }, createdAt: now(),
    });
    P(wikron, 'Kurma Ajwa 500 g', 85000, 'Makanan');
    P(wikron, 'Sajadah Travel Lipat', 65000, 'Perlengkapan Ibadah');
    P(abbasy, 'Mukena Katun Jepang', 189000, 'Busana Muslim');
    P(sultan, 'Madu Murni 250 ml', 75000, 'Makanan');
    P(kopi, 'Kopi Arabika Bubuk 200 g', 62000, 'Makanan');
    P(abbasy, "Set Iqra' 1–6", 54000, 'Buku');
  }

  const faq = [
    { q: 'Bagaimana cara berinfaq?', a: 'Buka menu Infaq, pilih keperluan, tentukan nominal, lalu bayar lewat QRIS. Kuitansi tersimpan di Riwayat infaq.' },
    { q: 'Bagaimana cara membuka toko?', a: 'Buka Akun > Toko saya (merchant), isi nama toko, lalu tambahkan produk. Toko gratis untuk jamaah.' },
    { q: 'Di mana mengambil pesanan?', a: "Pilihan default adalah serambi depan masjid, Jum'at ba'da sholat, atau diantar satu cluster bila penjual menyediakan." },
    { q: 'Bagaimana mengunduh kuitansi?', a: 'Buka Riwayat infaq, pilih transaksi, lalu ketuk Kuitansi.' },
  ];

  const notifications = [
    { title: 'Pengumuman DKM', body: "Sholat Jum'at dimajukan pukul 11.45", type: 'kegiatan', route: '/kegiatan', at: day(-1) },
    { title: 'Laporan kas November', body: 'Laporan bulan ini sudah terbit', type: 'laporan', route: '/laporan', at: day(-2) },
  ].map((n) => ({ id: uid(), userId: null, readBy: [], ...n }));

  return {
    counters: { donation: 1283, order: 1000 },
    settings: {
      fitrahPerPerson: 45000, fitrahRiceKg: 2.5, fidyahPerDay: 45000,
      goldPricePerGram: 1300000, nisabGoldGrams: 85, cashOpeningBalance: 120000000,
      mosque: { name: 'Masjid Saifillah', area: 'Cluster Sevilla BSD', lat: -6.3011, lng: 106.6526, whatsapp: '6281200000000' },
    },
    users, otps: [], categories, campaigns, kajian, reminders: [], kegiatan, cashEntries, cameras,
    donations: [], recurring: [], payments: [], merchants, products, orders: [], faq, notifications,
    _campaignId: campaignId,
  };
}
module.exports = { build };
