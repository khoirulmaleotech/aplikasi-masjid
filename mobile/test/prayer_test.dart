import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_saifillah/core/format.dart';
import 'package:masjid_saifillah/core/prayer.dart';

void main() {
  test('arah kiblat dari BSD City sekitar 295 derajat (barat laut)', () {
    final q = qiblaBearing(masjidLat, masjidLng);
    expect(q, inInclusiveRange(293.0, 297.0));
    expect(compassName(q), 'Barat Laut');
  });

  test('waktu sholat berurutan dan masuk akal untuk BSD', () {
    final t = prayerTimesFor(DateTime(2026, 11, 29), lat: masjidLat, lng: masjidLng);
    final l = t.list.map((e) => e.value).toList();
    for (var i = 1; i < l.length; i++) {
      expect(l[i].isAfter(l[i - 1]), isTrue);
    }
    expect(l[0].hour, 4); // Subuh
    expect(l[1].hour, 11); // Dzuhur
    expect(l[2].hour, 15); // Ashar
    expect(l[3].hour, 17); // Maghrib (sebelum 18.00)
    expect(l[4].hour, 19); // Isya
  });

  test('sholat berikutnya setelah Isya adalah Subuh besok', () {
    final n = nextPrayer(DateTime(2026, 11, 29, 22), lat: masjidLat, lng: masjidLng);
    expect(n.name, 'Subuh');
    expect(n.time.day, 30);
  });

  test('format rupiah', () {
    expect(rupiah(34200000), 'Rp 34.200.000');
    expect(rupiahShort(42600000), 'Rp 42,6 jt');
  });
}
