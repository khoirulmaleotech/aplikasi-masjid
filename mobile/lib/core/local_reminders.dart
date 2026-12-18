import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as time_data;
import 'package:timezone/timezone.dart' as tz;

import 'api.dart';
import 'reminder_plan.dart';
import 'stores.dart';

class LocalReminders with WidgetsBindingObserver {
  LocalReminders(this.api, this.auth);

  final Api api;
  final AuthStore auth;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  SharedPreferences? _prefs;
  tz.Location? _jakarta;
  Timer? _refresh;
  Future<void> _queue = Future.value();
  void Function(String)? _openRoute;
  String? _pendingRoute;
  bool _started = false;

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void onOpenRoute(void Function(String) navigate) {
    _openRoute = navigate;
    final route = _pendingRoute;
    if (route != null) {
      _pendingRoute = null;
      navigate(route);
    }
  }

  void _handleRoute(String? route) {
    if (route == null || !route.startsWith('/')) return;
    if (_openRoute == null) {
      _pendingRoute = route;
    } else {
      _openRoute!(route);
    }
  }

  Future<void> start() async {
    if (!supported || _started) return;
    time_data.initializeTimeZones();
    _jakarta = tz.getLocation('Asia/Jakarta');
    _prefs = await SharedPreferences.getInstance();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _handleRoute(response.payload),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      _handleRoute(launch?.notificationResponse?.payload);
    }
    _started = true;
    auth.addListener(sync);
    WidgetsBinding.instance.addObserver(this);
    _refresh = Timer.periodic(const Duration(hours: 6), (_) => sync());
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) sync();
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final allowed = await android.requestNotificationsPermission() ?? false;
      if (allowed && (await android.canScheduleExactNotifications()) != true) {
        await android.requestExactAlarmsPermission();
      }
      await sync();
      return allowed;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final allowed =
        await ios?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
    await sync();
    return allowed;
  }

  Future<void> sync() {
    if (!supported || !_started || _prefs == null) return Future.value();
    _queue = _queue.then((_) => _sync()).catchError((Object error) {
      debugPrint('Gagal menjadwalkan notifikasi lokal: $error');
    });
    return _queue;
  }

  Future<void> _sync() async {
    final prefs = _prefs!;
    final oldIds =
        prefs.getStringList('local_reminder_ids') ?? const <String>[];
    for (final raw in oldIds) {
      final id = int.tryParse(raw);
      if (id != null) await _plugin.cancel(id);
    }
    await prefs.setStringList('local_reminder_ids', []);

    final user = auth.user;
    final userId = user?['id']?.toString();
    if (userId == null) return;
    final settings = (user?['settings'] as Map?) ?? {};
    final adzan = settings['adzan'] == true;
    final kajian = settings['kajian'] == true;
    if (!adzan && !kajian) return;

    var reminded = <Map<String, dynamic>>[];
    if (kajian) {
      final cacheKey = 'local_kajian_$userId';
      try {
        final response = await api.get('/kajian');
        reminded = (response['items'] as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .where((item) => item['reminded'] == true)
            .toList();
        await prefs.setString(cacheKey, jsonEncode(reminded));
      } catch (_) {
        final cached = prefs.getString(cacheKey);
        if (cached != null) {
          try {
            reminded = (jsonDecode(cached) as List)
                .map((item) => Map<String, dynamic>.from(item as Map))
                .toList();
          } catch (_) {}
        }
      }
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exact =
        android == null ||
        (await android.canScheduleExactNotifications()) == true;
    final plan = buildReminderPlan(
      now: tz.TZDateTime.from(DateTime.now(), _jakarta!),
      location: _jakarta!,
      adzan: adzan,
      kajian: kajian,
      prayerDays: android == null ? 10 : 30,
      maxPending: android == null ? 64 : 250,
      remindedKajian: reminded,
    );
    await prefs.setStringList(
      'local_reminder_ids',
      plan.map((entry) => '${entry.id}').toList(),
    );
    for (final entry in plan) {
      await _plugin.zonedSchedule(
        entry.id,
        entry.title,
        entry.body,
        entry.at,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'masjid_reminders',
            'Pengingat Masjid',
            channelDescription: 'Waktu sholat dan kajian',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: entry.route,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  void dispose() {
    _refresh?.cancel();
    auth.removeListener(sync);
    WidgetsBinding.instance.removeObserver(this);
  }
}
