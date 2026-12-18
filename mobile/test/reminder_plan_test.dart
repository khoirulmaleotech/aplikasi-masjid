import 'package:flutter_test/flutter_test.dart';
import 'package:masjid_saifillah/core/prayer.dart';
import 'package:masjid_saifillah/core/reminder_plan.dart';
import 'package:timezone/data/latest.dart' as time_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  time_data.initializeTimeZones();
  final jakarta = tz.getLocation('Asia/Jakarta');
  final now = tz.TZDateTime(jakarta, 2026, 12, 17, 0);

  test('schedules five daily prayer times in Jakarta and respects settings', () {
    final plan = buildReminderPlan(now: now, location: jakarta, adzan: true, kajian: false, prayerDays: 2, maxPending: 64, remindedKajian: []);
    expect(plan, hasLength(10));
    final prayer = prayerTimesFor(DateTime(2026, 12, 17), lat: masjidLat, lng: masjidLng).list.first;
    expect(plan.first.at.hour, prayer.value.hour);
    expect(plan.first.at.minute, prayer.value.minute);
    expect(plan.first.title, 'Waktu Subuh');
    expect(plan.every((entry) => entry.route == '/beranda' && entry.at.isAfter(now)), isTrue);
    expect(buildReminderPlan(now: now, location: jakarta, adzan: false, kajian: false, prayerDays: 2, maxPending: 64, remindedKajian: []), isEmpty);
  });

  test('only reminded future kajian are scheduled one hour before start', () {
    final items = [
      {'id': 'a', 'title': 'Tafsir', 'startsAt': '2026-12-17T05:00:00.000Z', 'reminded': true},
      {'id': 'b', 'title': 'Fiqih', 'startsAt': '2026-12-17T06:00:00.000Z', 'reminded': false},
      {'id': 'c', 'title': 'Lama', 'startsAt': '2026-12-16T05:00:00.000Z', 'reminded': true},
    ];
    final plan = buildReminderPlan(now: now, location: jakarta, adzan: false, kajian: true, prayerDays: 0, maxPending: 64, remindedKajian: items);
    expect(plan, hasLength(1));
    expect(plan.single.route, '/kajian/a');
    expect(plan.single.at.hour, 11);
    expect(plan.single.at.minute, 0);
  });
}
