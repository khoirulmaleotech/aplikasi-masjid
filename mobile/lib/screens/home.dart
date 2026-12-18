import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../core/prayer.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _t;
  DateTime _now = DateTime.now();
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<Json> _load() async {
    final api = context.read<Api>();
    final r = await Future.wait([
      api.get('/infaq/featured'),
      api.get('/kajian'),
      api.get('/notifications'),
    ]);
    return {'featured': (r[0] as Map)['campaign'], 'kajian': (r[1] as Map)['items'], 'unread': (r[2] as Map)['unread']};
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final next = nextPrayer(_now, lat: masjidLat, lng: masjidLng);
    final today = prayerTimesFor(_now, lat: masjidLat, lng: masjidLng);
    return SafeArea(
      child: Loader<Json>(
        load: _load,
        builder: (ctx, data, reload) {
          final featured = data['featured'] as Map?;
          final kajian = (data['kajian'] as List).cast<Map>();
          final unread = (data['unread'] as num).toInt();
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
              Row(children: [
                const Logo(size: 48),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text("Assalamu'alaikum", style: context.t.small.copyWith(color: c.inkMuted)),
                  Text('Masjid Saifillah', style: context.t.title),
                ])),
                Semantics(
                  button: true, label: unread > 0 ? 'Notifikasi, $unread belum dibaca' : 'Notifikasi',
                  child: InkWell(
                    borderRadius: Rad.rMd,
                    onTap: () async {
                      await context.push('/notifikasi');
                      reload();
                    },
                    child: Container(
                      width: 44, height: 44, alignment: Alignment.center,
                      decoration: BoxDecoration(borderRadius: Rad.rMd, border: Border.all(color: c.borderStrong, width: 1.5)),
                      child: Stack(clipBehavior: Clip.none, children: [
                        Icon(Icons.notifications_none_rounded, color: c.ink),
                        if (unread > 0) Positioned(right: 0, top: 0, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: c.brown, shape: BoxShape.circle, border: Border.all(color: c.surface, width: 1.5)))),
                      ]),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              // Kartu sholat (satu blok kunci pada layar ini)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: c.brand, borderRadius: Rad.rLg),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('WAKTU SHOLAT MASJID SAIFILLAH · BSD CITY', style: context.t.caption.copyWith(color: c.onBrand.withValues(alpha: 0.85))),
                  const SizedBox(height: 8),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(next.name, style: context.t.display.copyWith(color: c.onBrand, fontSize: 40, height: 1.1)),
                    const SizedBox(width: 12),
                    Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('${jam(next.time)} WIB', style: context.t.title.copyWith(color: c.onBrand))),
                  ]),
                  const SizedBox(height: 4),
                  Text('Adzan dalam ${countdown(next.time.difference(_now))}', style: context.t.small.copyWith(color: c.onBrand)),
                  const SizedBox(height: 16),
                  Row(children: [
                    for (final e in today.list)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8), margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            borderRadius: Rad.rMd,
                            color: e.key == next.name ? c.onBrand.withValues(alpha: 0.2) : Colors.transparent,
                          ),
                          child: Column(children: [
                            Text(e.key, style: TextStyle(fontSize: 12, color: c.onBrand.withValues(alpha: 0.9))),
                            const SizedBox(height: 2),
                            Text(jam(e.value), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.onBrand)),
                          ]),
                        ),
                      ),
                  ]),
                ]),
              ),
              const SizedBox(height: 20),
              // Menu cepat 4x2
              GridView.count(
                crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.9,
                children: [
                  _Quick(Icons.volunteer_activism, 'Infaq', () => context.go('/infaq')),
                  _Quick(Icons.storefront, 'Toko', () => context.go('/toko')),
                  _Quick(Icons.menu_book, 'Kajian', () => context.go('/kajian')),
                  if (false) _Quick(Icons.videocam_outlined, 'CCTV', () => context.push('/cctv')),
                  _Quick(Icons.receipt_long_outlined, 'Laporan', () => context.push('/laporan')),
                  _Quick(Icons.event_outlined, 'Kegiatan', () => context.push('/kegiatan')),
                  _Quick(Icons.explore_outlined, 'Arah Kiblat', () => context.push('/kiblat')),
                  _Quick(Icons.apps_rounded, 'Lainnya', () => context.go('/akun')),
                ],
              ),
              const SizedBox(height: 20),
              if (featured != null) _Featured(featured: featured),
              const SizedBox(height: 24),
              Row(children: [
                Expanded(child: Text('Kajian terdekat', style: context.t.title)),
                TextButton(onPressed: () => context.go('/kajian'), child: Text('Lihat semua', style: context.t.smallStrong.copyWith(color: c.brand))),
              ]),
              if (kajian.isEmpty) const EmptyView('Belum ada jadwal kajian', icon: Icons.menu_book_outlined),
              for (final k in kajian.take(2)) ...[const SizedBox(height: 8), KajianTile(k: k.cast<String, dynamic>())],
            ]),
          );
        },
      ),
    );
  }
}

class _Quick extends StatelessWidget {
  const _Quick(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, label: label,
        child: InkWell(
          borderRadius: Rad.rMd, onTap: onTap,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconBox(icon: icon, size: 52, radius: 12),
            const SizedBox(height: 6),
            Text(label, style: context.t.small.copyWith(fontSize: 12), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      );
}

class _Featured extends StatelessWidget {
  const _Featured({required this.featured});
  final Map featured;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final collected = (featured['collected'] as num).toInt();
    final target = (featured['target'] as num).toInt();
    final pct = target == 0 ? 0.0 : (collected / target).clamp(0.0, 1.0);
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: SectionLabel('Infaq pilihan', color: c.brown)),
          Text('${featured['daysLeft']} hari lagi', style: context.t.caption),
        ]),
        const SizedBox(height: 8),
        Text('${featured['title']}', style: context.t.title),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: c.sand, color: c.brand)),
        const SizedBox(height: 8),
        Row(children: [
          Text(rupiah(collected), style: context.t.bodyStrong),
          const SizedBox(width: 8),
          Expanded(child: Text('dari ${rupiah(target)}', style: context.t.small.copyWith(color: c.inkMuted))),
        ]),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Infaq sekarang',
          onPressed: () => context.push('/infaq/bayar', extra: {'categoryId': featured['categoryId'], 'campaignId': featured['id'], 'title': featured['title']}),
        ),
      ]),
    );
  }
}

/// Kartu kajian ringkas (dipakai di beranda & jadwal)
class KajianTile extends StatelessWidget {
  const KajianTile({super.key, required this.k});
  final Map<String, dynamic> k;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final d = parseTime(k['startsAt'] as String);
    return Panel(
      onTap: () => context.push('/kajian/${k['id']}'),
      child: Row(children: [
        Container(
          width: 56, padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: c.sand, borderRadius: Rad.rMd),
          child: Column(children: [
            Text(hariPendek(d), style: context.t.caption.copyWith(color: c.brown)),
            Text('${d.day}', style: context.t.title),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${k['title']}', style: context.t.bodyStrong),
          Text('${k['speaker']} · ${jam(d)} WIB', style: context.t.small.copyWith(color: c.inkMuted)),
        ])),
        Icon(Icons.chevron_right_rounded, color: c.inkMuted),
      ]),
    );
  }
}
