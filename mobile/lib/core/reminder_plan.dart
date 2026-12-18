import 'package:timezone/timezone.dart' as tz;
import 'prayer.dart';

class ReminderEntry {
  const ReminderEntry(this.id, this.at, this.title, this.body, this.route);
  final int id;
  final tz.TZDateTime at;
  final String title;
  final String body;
  final String route;
}

List<ReminderEntry> buildReminderPlan({
  required tz.TZDateTime now,
  required tz.Location location,
  required bool adzan,
  required bool kajian,
  required int prayerDays,
  required int maxPending,
  required List<Map<String, dynamic>> remindedKajian,
}) {
  final entries = <ReminderEntry>[];
  if (adzan) {
    for (var day = 0; day < prayerDays; day++) {
      final date = tz.TZDateTime(location, now.year, now.month, now.day + day);
      final times = prayerTimesFor(
        DateTime(date.year, date.month, date.day),
        lat: masjidLat,
        lng: masjidLng,
      );
      for (var i = 0; i < times.list.length; i++) {
        final prayer = times.list[i];
        final at = tz.TZDateTime(
          location,
          date.year,
          date.month,
          date.day,
          prayer.value.hour,
          prayer.value.minute,
        );
        if (!at.isAfter(now)) continue;
        entries.add(
          ReminderEntry(
            1000 + day * 5 + i,
            at,
            'Waktu ${prayer.key}',
            'Waktu sholat ${prayer.key} telah tiba di Masjid Saifillah.',
            '/beranda',
          ),
        );
      }
    }
  }
  if (kajian) {
    final upcoming = <ReminderEntry>[];
    for (final item in remindedKajian) {
      if (item['reminded'] != true ||
          item['id'] is! String ||
          item['startsAt'] is! String) {
        continue;
      }
      final startsAt = DateTime.tryParse(item['startsAt'] as String);
      if (startsAt == null) continue;
      final at = tz.TZDateTime.from(
        startsAt.subtract(const Duration(hours: 1)),
        location,
      );
      if (!at.isAfter(now)) continue;
      upcoming.add(
        ReminderEntry(
          0,
          at,
          'Kajian segera dimulai',
          '${item['title'] ?? 'Kajian'} dimulai satu jam lagi.',
          '/kajian/${item['id']}',
        ),
      );
    }
    upcoming.sort((a, b) => a.at.compareTo(b.at));
    final available = (maxPending - entries.length).clamp(0, 20);
    for (var i = 0; i < upcoming.length && i < available; i++) {
      final item = upcoming[i];
      entries.add(
        ReminderEntry(2000 + i, item.at, item.title, item.body, item.route),
      );
    }
  }
  return entries;
}
