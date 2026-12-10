import 'dart:math' as m;

/// Waktu sholat (metode Kemenag RI: Subuh 20°, Isya 18°, Ashar mazhab Syafi'i, ihtiyat +2 menit)
/// dan arah kiblat. Dihitung lokal sehingga bekerja tanpa internet.
class PrayerTimes {
  PrayerTimes(this.date, this.times);
  final DateTime date;
  final Map<String, DateTime> times; // subuh, dzuhur, ashar, maghrib, isya
  static const names = ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya'];
  static const keys = ['subuh', 'dzuhur', 'ashar', 'maghrib', 'isya'];

  List<MapEntry<String, DateTime>> get list => [for (var i = 0; i < 5; i++) MapEntry(names[i], times[keys[i]]!)];
}

class NextPrayer {
  NextPrayer(this.name, this.time);
  final String name;
  final DateTime time;
}

double _rad(double d) => d * m.pi / 180;
double _deg(double r) => r * 180 / m.pi;
double _fix(double a, double b) {
  a -= b * (a / b).floorToDouble();
  return a < 0 ? a + b : a;
}
double _sin(double d) => m.sin(_rad(d));
double _cos(double d) => m.cos(_rad(d));
double _tan(double d) => m.tan(_rad(d));
double _acos(double x) => _deg(m.acos(x.clamp(-1.0, 1.0)));
double _atan2(double y, double x) => _deg(m.atan2(y, x));

double _julian(int y, int mo, int d) {
  if (mo <= 2) {
    y -= 1;
    mo += 12;
  }
  final a = (y / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (y + 4716)).floorToDouble() + (30.6001 * (mo + 1)).floorToDouble() + d + b - 1524.5;
}

class _Sun {
  _Sun(this.decl, this.eqt);
  final double decl, eqt;
}

_Sun _sun(double jd) {
  final d = jd - 2451545.0;
  final g = _fix(357.529 + 0.98560028 * d, 360);
  final q = _fix(280.459 + 0.98564736 * d, 360);
  final l = _fix(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g), 360);
  final e = 23.439 - 0.00000036 * d;
  final ra = _fix(_atan2(_cos(e) * _sin(l), _cos(l)) / 15, 24);
  return _Sun(_deg(m.asin(_sin(e) * _sin(l))), q / 15 - ra);
}

PrayerTimes prayerTimesFor(DateTime day, {required double lat, required double lng, double tz = 7}) {
  final jd = _julian(day.year, day.month, day.day) - lng / (15 * 24);
  double mid(double t) => _fix(12 - _sun(jd + t).eqt, 24);
  double angleTime(double angle, double t, {bool ccw = false}) {
    final dec = _sun(jd + t).decl;
    final noon = mid(t);
    final v = _acos((-_sin(angle) - _sin(dec) * _sin(lat)) / (_cos(dec) * _cos(lat))) / 15;
    return noon + (ccw ? -v : v);
  }

  double asr(double factor, double t) {
    final dec = _sun(jd + t).decl;
    final angle = -_deg(m.atan(1 / (factor + _tan((lat - dec).abs()))));
    return angleTime(angle, t);
  }

  final raw = {
    'subuh': angleTime(20, 5 / 24, ccw: true),
    'dzuhur': mid(12 / 24),
    'ashar': asr(1, 13 / 24),
    'maghrib': angleTime(0.833, 18 / 24),
    'isya': angleTime(18, 18 / 24),
  };
  final base = DateTime(day.year, day.month, day.day);
  final out = <String, DateTime>{};
  raw.forEach((k, h) {
    final local = _fix(h + tz - lng / 15, 24);
    final minutes = (local * 60).ceil() + 2; // pembulatan + ihtiyat
    out[k] = base.add(Duration(minutes: minutes));
  });
  return PrayerTimes(base, out);
}

NextPrayer nextPrayer(DateTime now, {required double lat, required double lng}) {
  final today = prayerTimesFor(now, lat: lat, lng: lng);
  for (final e in today.list) {
    if (e.value.isAfter(now)) return NextPrayer(e.key, e.value);
  }
  final tomorrow = prayerTimesFor(now.add(const Duration(days: 1)), lat: lat, lng: lng);
  return NextPrayer('Subuh', tomorrow.times['subuh']!);
}

/// Arah kiblat (derajat dari utara sejati)
double qiblaBearing(double lat, double lng) {
  const kLat = 21.4225, kLng = 39.8262;
  final dl = _rad(kLng - lng);
  final p1 = _rad(lat), p2 = _rad(kLat);
  final y = m.sin(dl);
  final x = m.cos(p1) * m.tan(p2) - m.sin(p1) * m.cos(dl);
  return _fix(_deg(m.atan2(y, x)), 360);
}

String compassName(double deg) {
  const n = ['Utara', 'Timur Laut', 'Timur', 'Tenggara', 'Selatan', 'Barat Daya', 'Barat', 'Barat Laut'];
  return n[((deg + 22.5) % 360 ~/ 45)];
}

String countdown(Duration d) {
  if (d.isNegative) return 'sekarang';
  final h = d.inHours, mnt = d.inMinutes % 60;
  if (h == 0) return '$mnt menit';
  return '$h jam $mnt menit';
}

/// Lokasi Masjid Saifillah, Cluster Sevilla BSD (BSD City, Tangerang Selatan)
const masjidLat = -6.3011;
const masjidLng = 106.6526;
