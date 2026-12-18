import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../core/pdf_export.dart';
import '../core/prayer.dart';
import '../core/stores.dart';
import '../core/local_reminders.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

Future<void> openWhatsApp(BuildContext context, String number, String text) async {
  final uri = Uri.parse('https://wa.me/$number?text=${Uri.encodeComponent(text)}');
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) snack(context, 'Tidak dapat membuka WhatsApp');
}

Future<String> _waNumber(BuildContext context) async {
  try {
    final r = await context.read<Api>().get('/help/faq');
    return '${r['whatsapp']}';
  } catch (_) {
    return '6281200000000';
  }
}

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final auth = context.watch<AuthStore>();
    Widget group(String label, List<Widget> kids) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 20, bottom: 4), child: SectionLabel(label)),
          ...kids,
        ]);
    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        Row(children: [
          Container(
            width: 56, height: 56, alignment: Alignment.center,
            decoration: BoxDecoration(color: c.brown, shape: BoxShape.circle),
            child: Text(auth.name.isEmpty ? '?' : auth.name.characters.first.toUpperCase(), style: context.t.title.copyWith(color: c.onBrown)),
          ),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(auth.name, style: context.t.title),
            Text('Warga Cluster Sevilla BSD${((auth.user?['block'] ?? '') as String).isEmpty ? '' : ' · ${auth.user!['block']}'}', style: context.t.small.copyWith(color: c.inkMuted)),
          ])),
        ]),
        group('Aktivitas saya', [
          MenuTile(icon: Icons.receipt_long_outlined, title: 'Riwayat infaq', subtitle: 'Bukti & kuitansi donasi', onTap: () => context.push('/riwayat')),
          MenuTile(icon: Icons.shopping_bag_outlined, title: 'Pesanan saya', subtitle: 'Lacak belanja di Toko Jamaah', onTap: () => context.push('/pesanan')),
          MenuTile(icon: Icons.notifications_active_outlined, title: 'Pengingat kajian', subtitle: 'Notifikasi adzan & kajian', onTap: () => context.push('/pengaturan')),
        ]),
        group('Layanan masjid', [
          MenuTile(icon: Icons.account_balance_wallet_outlined, title: 'Laporan kas', subtitle: 'Transparansi pemasukan & pengeluaran', onTap: () => context.push('/laporan')),
          if (false) MenuTile(icon: Icons.videocam_outlined, title: 'CCTV masjid', subtitle: 'Pantau area umum', onTap: () => context.push('/cctv')),
          MenuTile(icon: Icons.explore_outlined, title: 'Arah kiblat', subtitle: 'Kompas & jadwal sholat', onTap: () => context.push('/kiblat')),
          MenuTile(icon: Icons.event_outlined, title: 'Kegiatan & pengumuman', subtitle: 'Agenda DKM dan RT', onTap: () => context.push('/kegiatan')),
        ]),
        group('Usaha & bantuan', [
          MenuTile(icon: Icons.storefront_outlined, title: 'Toko saya (merchant)', subtitle: auth.isMerchant ? 'Kelola produk dan pesanan' : 'Buka toko gratis untuk jamaah', onTap: () => context.push('/merchant')),
          MenuTile(icon: Icons.help_outline_rounded, title: 'Pusat bantuan', subtitle: 'Hubungi pengurus DKM', onTap: () => context.push('/bantuan')),
          MenuTile(icon: Icons.settings_outlined, title: 'Pengaturan', subtitle: 'Notifikasi, bahasa, tema gelap', onTap: () => context.push('/pengaturan')),
        ]),
        const SizedBox(height: 20),
        OutlineButton2(label: 'Keluar', icon: Icons.logout_rounded, onPressed: () => context.read<AuthStore>().logout()),
      ]),
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final api = context.read<Api>();
    IconData icon(String t) => switch (t) { 'infaq' => Icons.volunteer_activism, 'toko' => Icons.shopping_bag_outlined, 'kegiatan' => Icons.campaign_outlined, 'laporan' => Icons.receipt_long_outlined, 'kajian' => Icons.menu_book_outlined, _ => Icons.notifications_none_rounded };
    return Screen(
      title: 'Notifikasi',
      child: Loader<List>(
        load: () async {
          final r = await api.get('/notifications');
          final items = r['items'] as List;
          if ((r['unread'] as num) > 0) api.post('/notifications/read').catchError((_) {});
          return items;
        },
        builder: (ctx, items, reload) {
          if (items.isEmpty) return const EmptyView('Belum ada notifikasi', icon: Icons.notifications_none_rounded);
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
              for (final n in items.cast<Map>())
                InkWell(
                  onTap: () {
                    final r = n['route'] as String?;
                    if (r != null && r.isNotEmpty) context.push(r);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12), constraints: const BoxConstraints(minHeight: 72),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      IconBox(icon: icon('${n['type']}')),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${n['title']}', style: context.t.bodyStrong.copyWith(fontWeight: n['read'] == true ? FontWeight.w500 : FontWeight.w700)),
                        Text('${n['body']}', style: context.t.small.copyWith(color: c.inkMuted)),
                      ])),
                      const SizedBox(width: 8),
                      Text(waktuRelatif(parseTime('${n['at']}')), style: context.t.small.copyWith(color: c.inkMuted, fontSize: 12)),
                    ]),
                  ),
                ),
            ]),
          );
        },
      ),
    );
  }
}

class CctvScreen extends StatefulWidget {
  const CctvScreen({super.key});
  @override
  State<CctvScreen> createState() => _CctvScreenState();
}

class _CctvScreenState extends State<CctvScreen> {
  int _sel = 0;
  int _tick = 0;
  Timer? _t;
  @override
  void initState() {
    super.initState();
    // Kamera berbasis snapshot di-refresh tiap 2 detik
    _t = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) setState(() => _tick++);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Widget _view(BuildContext context, Map cam, {double? h}) {
    final c = context.c;
    final url = cam['streamUrl'] as String?;
    return Container(
      height: h, color: const Color(0xFF14100C), alignment: Alignment.center,
      child: url == null
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.videocam_off_outlined, color: Colors.white54, size: 32),
              const SizedBox(height: 8),
              Text('Siaran belum dikonfigurasi', style: context.t.small.copyWith(color: Colors.white70)),
            ])
          : Image.network('$url${url.contains('?') ? '&' : '?'}t=$_tick', fit: BoxFit.cover, width: double.infinity, height: h, gaplessPlayback: true, errorBuilder: (_, __, ___) => Text('Kamera tidak terjangkau', style: TextStyle(color: c.onBrand))),
    );
  }

  Widget _live(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: context.c.brown, borderRadius: Rad.rSm),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: context.c.onBrown, shape: BoxShape.circle)),
          const SizedBox(width: 4),
          Text('LIVE', style: TextStyle(color: context.c.onBrown, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'CCTV masjid',
      child: Loader<List>(
        load: () async => (await context.read<Api>().get('/cctv'))['items'] as List,
        builder: (ctx, cams, _) {
          if (cams.isEmpty) return const EmptyView('Belum ada kamera', icon: Icons.videocam_off_outlined);
          final sel = cams[_sel.clamp(0, cams.length - 1)] as Map;
          return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
            const SectionLabel('Tampilan kamera'),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: Rad.rLg,
              child: Stack(children: [
                AspectRatio(aspectRatio: 16 / 9, child: _view(context, sel)),
                Positioned(left: 12, top: 12, child: _live(context)),
              ]),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${sel['name']}', style: context.t.bodyStrong),
                Text('${cams.length} kamera aktif', style: context.t.small.copyWith(color: c.inkMuted)),
              ])),
              TextButton.icon(
                onPressed: () => showDialog(
                  context: context,
                  builder: (d) => Dialog.fullscreen(child: Stack(children: [Positioned.fill(child: _view(context, sel)), Positioned(right: 8, top: 8, child: SafeArea(child: IconButton(color: Colors.white, tooltip: 'Tutup', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(d))))])),
                ),
                icon: const Icon(Icons.fullscreen_rounded), label: Text('Layar penuh', style: context.t.smallStrong.copyWith(color: c.brand)),
              ),
            ]),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: cams.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.6),
              itemBuilder: (_, i) {
                final cam = cams[i] as Map;
                return InkWell(
                  borderRadius: Rad.rMd, onTap: () => setState(() => _sel = i),
                  child: Container(
                    decoration: BoxDecoration(borderRadius: Rad.rMd, border: Border.all(color: i == _sel ? c.brand : Colors.transparent, width: 2)),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Stack(children: [
                        Positioned.fill(child: _view(context, cam)),
                        Positioned(left: 6, top: 6, child: _live(context)),
                        Positioned(left: 8, bottom: 6, child: Text('${cam['name']}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, shadows: [Shadow(blurRadius: 4)]))),
                      ]),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            Panel(
              color: c.sand,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.shield_outlined),
                const SizedBox(width: 12),
                Expanded(child: Text('Kamera hanya dipasang di area umum. Tempat wudhu, toilet, dan ruang sholat akhwat tidak termasuk. Siaran hanya untuk jamaah yang sudah masuk akun.', style: context.t.small)),
              ]),
            ),
            const SizedBox(height: 12),
            OutlineButton2(label: 'Laporkan temuan ke pengurus', icon: Icons.flag_outlined, onPressed: () async => openWhatsApp(context, await _waNumber(context), 'Assalamu\'alaikum, saya ingin melaporkan temuan di area masjid: ')),
          ]);
        },
      ),
    );
  }
}

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String _tab = 'Pemasukan';
  String get _key => '${_month.year}-${_month.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'Laporan kas',
      child: Loader<Map<String, dynamic>>(
        key: ValueKey(_key),
        load: () async => Map<String, dynamic>.from(await context.read<Api>().get('/reports/cash', query: {'month': _key}) as Map),
        builder: (ctx, r, reload) {
          final entries = (r['entries'] as List).cast<Map>().where((e) => e['type'] == (_tab == 'Pemasukan' ? 'in' : 'out')).toList();
          final asOf = parseTime('${r['asOf']}');
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
              Container(
                padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: c.brand, borderRadius: Rad.rLg),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('SALDO KAS · PER ${asOf.day} ${bulanPendek(asOf.month).toUpperCase()} ${asOf.year}', style: context.t.caption.copyWith(color: c.onBrand.withValues(alpha: 0.85))),
                  const SizedBox(height: 4),
                  Text(rupiah(r['balance'] as num), style: context.t.heading.copyWith(color: c.onBrand, fontSize: 32)),
                  const SizedBox(height: 4),
                  Text('Dikelola ${r['managedBy']}', style: context.t.small.copyWith(color: c.onBrand)),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                IconButton(tooltip: 'Bulan sebelumnya', onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)), icon: const Icon(Icons.chevron_left_rounded)),
                Expanded(child: Text('${bulanNama(_month.month)} ${_month.year}', style: context.t.bodyStrong, textAlign: TextAlign.center)),
                IconButton(tooltip: 'Bulan berikutnya', onPressed: _month.isBefore(DateTime(DateTime.now().year, DateTime.now().month)) ? () => setState(() => _month = DateTime(_month.year, _month.month + 1)) : null, icon: const Icon(Icons.chevron_right_rounded)),
              ]),
              Row(children: [
                Expanded(child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SectionLabel('Masuk ${bulanNama(_month.month)}'), const SizedBox(height: 4), Text(rupiahShort(r['totalIn'] as num), style: context.t.title)]))),
                const SizedBox(width: 12),
                Expanded(child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SectionLabel('Keluar ${bulanNama(_month.month)}'), const SizedBox(height: 4), Text(rupiahShort(r['totalOut'] as num), style: context.t.title)]))),
              ]),
              const SizedBox(height: 16),
              ChipRow(options: const ['Pemasukan', 'Pengeluaran'], selected: _tab, onSelect: (v) => setState(() => _tab = v), padding: EdgeInsets.zero),
              const SizedBox(height: 8),
              if (entries.isEmpty) const EmptyView('Belum ada catatan bulan ini', icon: Icons.receipt_long_outlined),
              for (final e in entries)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10), constraints: const BoxConstraints(minHeight: 64),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
                  child: Row(children: [
                    IconBox(icon: e['type'] == 'in' ? Icons.south_west_rounded : Icons.north_east_rounded),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${e['title']}', style: context.t.bodyStrong),
                      Text('${parseTime('${e['at']}').day} ${bulanPendek(parseTime('${e['at']}').month)} · ${e['note']}', style: context.t.small.copyWith(color: c.inkMuted)),
                    ])),
                    Text('${e['type'] == 'in' ? '+' : '−'} ${rupiah(e['amount'] as num)}', style: context.t.bodyStrong.copyWith(color: e['type'] == 'in' ? c.brand : c.brown)),
                  ]),
                ),
              const SizedBox(height: 16),
              OutlineButton2(label: 'Unduh laporan bulanan (PDF)', icon: Icons.download_rounded, onPressed: () async {
                try {
                  await shareCashReport(r);
                } catch (_) {
                  if (context.mounted) snack(context, 'Gagal membuat PDF');
                }
              }),
            ]),
          );
        },
      ),
    );
  }
}

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});
  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  final double _qibla = qiblaBearing(masjidLat, masjidLng);
  Stream<CompassEvent>? _events;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) _events = FlutterCompass.events;
  }

  void _calibrate() => showDialog(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Kalibrasi kompas'),
          content: const Text('Jauhkan ponsel dari logam dan magnet, lalu gerakkan ponsel membentuk angka 8 beberapa kali.'),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Mengerti'))],
        ),
      );

  Widget _dial(BuildContext context, double? heading) {
    final c = context.c;
    final diff = heading == null ? 0.0 : ((_qibla - heading + 540) % 360) - 180;
    final aligned = heading != null && diff.abs() < 3;
    if (aligned && !_wasAligned) HapticFeedback.mediumImpact();
    _wasAligned = aligned;
    final ang = heading == null ? _qibla : _qibla - heading;
    return SizedBox(
      width: 260, height: 260,
      child: Stack(alignment: Alignment.center, children: [
        Container(width: 260, height: 260, decoration: BoxDecoration(shape: BoxShape.circle, color: c.surfaceRaised, border: Border.all(color: aligned ? c.brand : c.borderStrong, width: aligned ? 4 : 2))),
        Transform.rotate(angle: (heading == null ? 0 : -heading) * math.pi / 180, child: Stack(alignment: Alignment.center, children: [
          for (final e in const {'U': 0.0, 'T': 90.0, 'S': 180.0, 'B': 270.0}.entries)
            Transform.rotate(angle: e.value * math.pi / 180, child: Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.only(top: 8), child: Text(e.key, style: context.t.smallStrong.copyWith(color: e.key == 'U' ? c.brown : c.inkMuted))))),
        ])),
        Transform.rotate(
          angle: ang * math.pi / 180,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.navigation_rounded, size: 72, color: c.brand),
            const SizedBox(height: 56),
          ]),
        ),
        Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: c.brown)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final times = prayerTimesFor(DateTime.now(), lat: masjidLat, lng: masjidLng);
    return Screen(
      title: 'Arah kiblat',
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        Row(children: [Icon(Icons.place_outlined, color: c.brown, size: 20), const SizedBox(width: 4), Text('BSD City, Tangerang Selatan', style: context.t.small.copyWith(color: c.inkMuted))]),
        const SizedBox(height: 16),
        Center(
          child: _events == null
              ? _dial(context, null)
              : StreamBuilder<CompassEvent>(stream: _events, builder: (_, s) => _dial(context, s.data?.heading)),
        ),
        const SizedBox(height: 16),
        Center(child: Text('${_qibla.round()}° ${compassName(_qibla)}', style: context.t.heading)),
        const SizedBox(height: 4),
        Text(_events == null ? 'Kompas sensor tidak tersedia di web. Arah kiblat dari utara sejati ditunjukkan oleh panah.' : 'Letakkan ponsel mendatar, lalu putar badan hingga panah biru lurus ke atas.', style: context.t.small.copyWith(color: c.inkMuted), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        OutlineButton2(label: 'Kalibrasi kompas', icon: Icons.sync_rounded, onPressed: _calibrate),
        const SizedBox(height: 24),
        const SectionLabel('Jadwal sholat hari ini'),
        const SizedBox(height: 8),
        Panel(
          child: Row(children: [
            for (final e in times.list)
              Expanded(child: Column(children: [Text(e.key, style: context.t.small.copyWith(fontSize: 12, color: c.inkMuted)), const SizedBox(height: 4), Text(jam(e.value), style: context.t.smallStrong)])),
          ]),
        ),
      ]),
    );
  }
}

class ActivitiesScreen extends StatefulWidget {
  const ActivitiesScreen({super.key});
  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  static const _f = {'Semua': 'semua', 'Pengumuman': 'pengumuman', 'Agenda DKM': 'dkm', 'Agenda RT': 'rt'};
  String _sel = 'Semua';
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'Kegiatan',
      child: Column(children: [
        ChipRow(options: _f.keys.toList(), selected: _sel, onSelect: (v) => setState(() => _sel = v)),
        const SizedBox(height: 8),
        Expanded(
          child: Loader<List>(
            key: ValueKey(_sel),
            load: () async => (await context.read<Api>().get('/kegiatan', query: {'type': _f[_sel]}))['items'] as List,
            builder: (ctx, items, reload) {
              final list = items.cast<Map>();
              final ann = list.where((k) => k['type'] == 'pengumuman').toList();
              final agenda = list.where((k) => k['type'] != 'pengumuman' && parseTime('${k['at']}').isAfter(DateTime.now().subtract(const Duration(days: 1)))).toList();
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                  if (list.isEmpty) const EmptyView('Belum ada kegiatan', icon: Icons.event_outlined),
                  for (final a in ann.reversed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: c.sand, borderRadius: Rad.rLg),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [Icon(Icons.campaign_outlined, color: c.brown, size: 20), const SizedBox(width: 8), Text('PENGUMUMAN PENTING', style: context.t.caption.copyWith(color: c.brown))]),
                          const SizedBox(height: 8),
                          Text('${a['title']}', style: context.t.title),
                          if ('${a['body']}'.isNotEmpty) Text('${a['body']}', style: context.t.small),
                        ]),
                      ),
                    ),
                  if (agenda.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const SectionLabel('Agenda pekan ini'),
                    const SizedBox(height: 8),
                  ],
                  for (final k in agenda)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
                      child: Row(children: [
                        Container(
                          width: 56, padding: const EdgeInsets.symmetric(vertical: 8), decoration: BoxDecoration(color: c.surfaceRaised, borderRadius: Rad.rMd),
                          child: Column(children: [
                            Text(bulanPendek(parseTime('${k['at']}').month).toUpperCase(), style: context.t.caption.copyWith(color: c.brown)),
                            Text('${parseTime('${k['at']}').day.toString().padLeft(2, '0')}', style: context.t.title),
                          ]),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${k['title']}', style: context.t.bodyStrong),
                          Text('${hariNama(parseTime('${k['at']}')).substring(0, 3)} · ${jam(parseTime('${k['at']}'))} WIB${'${k['place']}'.isEmpty ? '' : ' · ${k['place']}'}', style: context.t.small.copyWith(color: c.inkMuted)),
                        ])),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: c.sand, borderRadius: Rad.rSm), child: Text('${k['type']}'.toUpperCase(), style: context.t.caption.copyWith(color: c.ink))),
                      ]),
                    ),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'Pusat bantuan',
      child: Loader<Map<String, dynamic>>(
        load: () async => Map<String, dynamic>.from(await context.read<Api>().get('/help/faq') as Map),
        builder: (ctx, r, _) => ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
          Text('Ada yang bisa dibantu?', style: context.t.heading),
          Text('Jawaban cepat dan kontak pengurus DKM.', style: context.t.small.copyWith(color: c.inkMuted)),
          const SizedBox(height: 16),
          for (final f in (r['items'] as List).cast<Map>())
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: c.surfaceRaised, borderRadius: Rad.rMd),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  title: Text('${f['q']}', style: context.t.bodyStrong),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16), expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text('${f['a']}', style: context.t.body)],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Panel(
            color: c.sand,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Masih butuh bantuan?', style: context.t.title),
              Text('Pengurus DKM membalas setiap hari pukul 08.00-20.00 WIB.', style: context.t.small),
              const SizedBox(height: 12),
              PrimaryButton(label: 'Hubungi via WhatsApp', icon: Icons.chat_outlined, onPressed: () => openWhatsApp(context, '${r['whatsapp']}', "Assalamu'alaikum, saya butuh bantuan terkait aplikasi Masjid Saifillah.")),
            ]),
          ),
        ]),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _toggle(BuildContext context, String k, bool v) async {
    try {
      await context.read<AuthStore>().setSetting(k, v);
      if (k == 'adzan' || k == 'kajian') await context.read<LocalReminders>().sync();
    } catch (e) {
      if (context.mounted) snack(context, errMsg(e));
    }
  }

  Future<void> _permission(BuildContext context) async {
    try {
      final allowed = await context.read<LocalReminders>().requestPermission();
      if (context.mounted) snack(context, allowed ? 'Notifikasi perangkat diizinkan' : 'Aktifkan izin notifikasi di pengaturan perangkat');
    } catch (e) {
      if (context.mounted) snack(context, errMsg(e));
    }
  }

  Future<void> _password(BuildContext context) async {
    final cur = TextEditingController(), next = TextEditingController();
    final api = context.read<Api>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Ubah kata sandi'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          AppField(label: 'Kata sandi lama', controller: cur, obscure: true),
          const SizedBox(height: 12),
          AppField(label: 'Kata sandi baru (min. 8 karakter)', controller: next, obscure: true),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
          TextButton(
            onPressed: () async {
              try {
                await api.post('/auth/password', {'current': cur.text, 'next': next.text});
                if (d.mounted) Navigator.pop(d, true);
              } catch (e) {
                if (d.mounted) snack(d, errMsg(e));
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    cur.dispose();
    next.dispose();
    if (ok == true && context.mounted) snack(context, 'Kata sandi diubah');
  }

  Future<void> _profile(BuildContext context) async {
    final auth = context.read<AuthStore>();
    final name = TextEditingController(text: auth.name), block = TextEditingController(text: '${auth.user?['block'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Data diri'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          AppField(label: 'Nama lengkap', controller: name),
          const SizedBox(height: 12),
          AppField(label: 'Blok / nomor rumah', controller: block),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: Text('Nomor WhatsApp: ${auth.user?['phone']}', style: Theme.of(d).textTheme.bodySmall)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
          TextButton(
            onPressed: () async {
              try {
                await auth.patchMe({'name': name.text, 'block': block.text});
                if (d.mounted) Navigator.pop(d, true);
              } catch (e) {
                if (d.mounted) snack(d, errMsg(e));
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    name.dispose();
    block.dispose();
    if (ok == true && context.mounted) snack(context, 'Data diri disimpan');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = (context.watch<AuthStore>().user?['settings'] as Map?) ?? {};
    Widget sw(String title, String sub, String key) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: context.t.bodyStrong), Text(sub, style: context.t.small.copyWith(color: c.inkMuted))])),
            Switch(value: s[key] == true, onChanged: (v) => _toggle(context, key, v)),
          ]),
        );
    Widget label(String t) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 4), child: SectionLabel(t));
    return Screen(
      title: 'Pengaturan',
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        label('Notifikasi'),
        sw('Adzan lima waktu', 'Pengingat saat masuk waktu sholat', 'adzan'),
        sw('Pengingat kajian', 'Satu jam sebelum kajian dimulai', 'kajian'),
        if (context.read<LocalReminders>().supported)
          MenuTile(icon: Icons.notifications_active_outlined, title: 'Izinkan notifikasi perangkat', subtitle: 'Diperlukan agar pengingat muncul di ponsel', onTap: () => _permission(context)),
        sw('Info pesanan', 'Status belanja di Toko Jamaah', 'pesanan'),
        label('Tampilan'),
        MenuTile(icon: Icons.language_rounded, title: 'Bahasa', subtitle: 'Bahasa Indonesia', onTap: () => snack(context, 'Saat ini baru tersedia Bahasa Indonesia')),
        Row(children: [
          Expanded(child: MenuTile(icon: Icons.dark_mode_outlined, title: 'Tema gelap', subtitle: 'Hemat baterai di malam hari', trailing: const SizedBox.shrink())),
          Switch(value: s['dark'] == true, onChanged: (v) => _toggle(context, 'dark', v)),
        ]),
        label('Akun'),
        MenuTile(icon: Icons.lock_outline_rounded, title: 'Ubah kata sandi', subtitle: 'Perbarui kata sandi akun', onTap: () => _password(context)),
        MenuTile(icon: Icons.person_outline_rounded, title: 'Data diri', subtitle: 'Nama, nomor WhatsApp, blok rumah', onTap: () => _profile(context)),
        const SizedBox(height: 20),
        OutlineButton2(label: 'Keluar', icon: Icons.logout_rounded, onPressed: () => context.read<AuthStore>().logout()),
      ]),
    );
  }
}
