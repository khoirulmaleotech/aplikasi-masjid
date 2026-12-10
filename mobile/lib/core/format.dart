String rupiah(num v) {
  final s = v.round().abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '${v < 0 ? '-' : ''}Rp $s';
}

String rupiahShort(num v) {
  if (v >= 1000000) {
    final m = v / 1000000;
    return 'Rp ${m.toStringAsFixed(1).replaceAll('.', ',').replaceAll(RegExp(r',0$'), '')} jt';
  }
  return rupiah(v);
}

const _hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', "Jum'at", 'Sabtu', 'Ahad'];
const _hariPendek = ['SEN', 'SEL', 'RAB', 'KAM', 'JUM', 'SAB', 'AHD'];
const _bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
const _bulanPendek = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

DateTime parseTime(String iso) => DateTime.parse(iso).toLocal();
String hariNama(DateTime d) => _hari[d.weekday - 1];
String hariPendek(DateTime d) => _hariPendek[d.weekday - 1];
String bulanNama(int m) => _bulan[m - 1];
String bulanPendek(int m) => _bulanPendek[m - 1];
String jam(DateTime d) => '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';
String tanggalPanjang(DateTime d) => '${hariNama(d)}, ${d.day} ${bulanNama(d.month)}';
String tanggalLengkap(DateTime d) => '${tanggalPanjang(d)} ${d.year}';
String tanggalPendek(DateTime d) => '${d.day.toString().padLeft(2, '0')} ${bulanPendek(d.month)} ${d.year}';
String tanggalJam(DateTime d) => '${d.day} ${bulanPendek(d.month)} ${d.year}, ${jam(d)} WIB';
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

String waktuRelatif(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24 && sameDay(d, DateTime.now())) return jam(d);
  return '${d.day} ${bulanPendek(d.month)}';
}
