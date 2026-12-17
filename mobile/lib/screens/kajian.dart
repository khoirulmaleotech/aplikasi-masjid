import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/api.dart';
import '../core/config.dart';
import '../core/format.dart';
import '../core/local_reminders.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

class KajianScreen extends StatefulWidget {
  const KajianScreen({super.key});
  @override
  State<KajianScreen> createState() => _KajianScreenState();
}

class _KajianScreenState extends State<KajianScreen> {
  static const _cats = ['Semua', 'Tafsir', 'Fiqih', 'Keluarga', 'Anak & Remaja', 'Tahsin'];
  late final List<DateTime> _days;
  DateTime? _day; // null = semua tanggal ke depan
  String _cat = 'Semua';
  int _rev = 0;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _days = [for (var i = 0; i < 7; i++) DateTime(n.year, n.month, n.day).add(Duration(days: i))];
    _day = _days.first;
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final r = await context.read<Api>().get('/kajian', query: {
      'category': _cat,
      if (_day != null) 'date': _day!.toIso8601String(),
    });
    return (r['items'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> _remind(Map<String, dynamic> k, VoidCallback refresh) async {
    try {
      final r = await context.read<Api>().post('/kajian/${k['id']}/remind');
      await context.read<LocalReminders>().sync();
      if (mounted) snack(context, r['reminded'] == true ? 'Pengingat dipasang, 1 jam sebelum mulai' : 'Pengingat dibatalkan');
      refresh();
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final first = _days.first;
    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Align(alignment: Alignment.centerLeft, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Jadwal Kajian', style: context.t.heading),
            Text('${bulanNama(first.month)} – ${bulanNama(_days.last.month)} ${_days.last.year}', style: context.t.small.copyWith(color: c.inkMuted)),
          ])),
        ),
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20), itemCount: _days.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final d = _days[i];
              final on = _day != null && sameDay(d, _day!);
              return Semantics(
                button: true, selected: on, label: tanggalPanjang(d),
                child: InkWell(
                  borderRadius: Rad.rMd, onTap: () => setState(() => _day = d),
                  child: Container(
                    width: 52, alignment: Alignment.center,
                    decoration: BoxDecoration(color: on ? c.brand : c.surface, borderRadius: Rad.rMd, border: Border.all(color: on ? c.brand : c.borderStrong, width: 1.5)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(hariPendek(d), style: context.t.caption.copyWith(color: on ? c.onBrand : c.inkMuted)),
                      Text('${d.day}', style: context.t.title.copyWith(color: on ? c.onBrand : c.ink)),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        ChipRow(options: _cats, selected: _cat, onSelect: (v) => setState(() => _cat = v)),
        const SizedBox(height: 8),
        Expanded(
          child: Loader<List<Map<String, dynamic>>>(
            key: ValueKey('$_cat-$_day-$_rev'),
            load: _load,
            builder: (ctx, items, reload) {
              if (items.isEmpty) return const EmptyView('Belum ada kajian untuk pilihan ini', icon: Icons.menu_book_outlined);
              final live = items.where((k) => k['live'] == true && sameDay(parseTime(k['startsAt'] as String), DateTime.now())).toList();
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                  if (live.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: c.brown, borderRadius: Rad.rLg),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text("HARI INI · ${live.first['slot'] ?? ''}".toUpperCase(), style: context.t.caption.copyWith(color: c.onBrown.withValues(alpha: 0.85))),
                        const SizedBox(height: 4),
                        Text('${live.first['title']}', style: context.t.title.copyWith(color: c.onBrown)),
                        Text('${live.first['speaker']} · ${live.first['place']} & siaran langsung', style: context.t.small.copyWith(color: c.onBrown)),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 44,
                          child: FilledButton.icon(
                            onPressed: () => context.push('/cctv'),
                            style: FilledButton.styleFrom(backgroundColor: c.onBrown, foregroundColor: c.brown, shape: RoundedRectangleBorder(borderRadius: Rad.rMd)),
                            icon: const Icon(Icons.play_circle_outline_rounded), label: const Text('Tonton siaran langsung', style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 16),
                  ],
                  for (final k in items) _KajianRow(k: k, onRemind: () => _remind(k, () => setState(() => _rev++))),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _KajianPoster extends StatelessWidget {
  const _KajianPoster({required this.url, this.showPlaceholder = true});
  final String? url;
  final bool showPlaceholder;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hasUrl = url != null && url!.trim().isNotEmpty;
    if (!hasUrl && !showPlaceholder) return const SizedBox.shrink();
    final origin = apiOrigin(context.read<Api>().baseUrl);
    final src = hasUrl ? (url!.startsWith('http') ? url! : '$origin$url') : null;
    Widget fallback() => Container(
          decoration: BoxDecoration(color: c.sand, borderRadius: Rad.rLg),
          alignment: Alignment.center,
          child: Stack(alignment: Alignment.center, children: [
            StarMotif(size: 160, color: c.surface.withValues(alpha: 0.45)),
            Text('POSTER KAJIAN', style: context.t.caption.copyWith(color: c.brown)),
          ]),
        );
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: Rad.rLg,
        child: src == null ? fallback() : Image.network(src, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback()),
      ),
    );
  }
}

class _KajianRow extends StatelessWidget {
  const _KajianRow({required this.k, required this.onRemind});
  final Map<String, dynamic> k;
  final VoidCallback onRemind;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final d = parseTime(k['startsAt'] as String);
    final on = k['reminded'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        onTap: () => context.push('/kajian/${k['id']}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if ((k['posterUrl'] as String?)?.isNotEmpty == true) ...[
            _KajianPoster(url: k['posterUrl'] as String?, showPlaceholder: false),
            const SizedBox(height: 12),
          ],
          Row(children: [
            Expanded(child: Text('${tanggalPanjang(d)}  ·  ${jam(d)}  ·  ${k['slot']}'.toUpperCase(), style: context.t.caption)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: c.sand, borderRadius: Rad.rSm),
              child: Text('${k['category']}', style: context.t.caption.copyWith(color: c.ink)),
            ),
          ]),
          const SizedBox(height: 6),
          Text('${k['title']}', style: context.t.bodyStrong),
          Text('${k['speaker']} · ${k['place']}', style: context.t.small.copyWith(color: c.inkMuted)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onRemind,
              style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: on ? c.brown : c.brand),
              icon: Icon(on ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 20),
              label: Text(on ? 'Pengingat aktif' : 'Ingatkan saya', style: context.t.smallStrong.copyWith(color: on ? c.brown : c.brand)),
            ),
          ),
        ]),
      ),
    );
  }
}

class KajianDetailScreen extends StatelessWidget {
  const KajianDetailScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'Detail kajian',
      child: Loader<Map<String, dynamic>>(
        load: () async => Map<String, dynamic>.from(await context.read<Api>().get('/kajian/$id') as Map),
        builder: (ctx, k, reload) {
          final d = parseTime(k['startsAt'] as String);
          var on = k['reminded'] == true;
          Widget info(IconData i, String t) => Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(children: [Icon(i, color: c.brown, size: 22), const SizedBox(width: 12), Expanded(child: Text(t, style: context.t.body))]),
              );
          return StatefulBuilder(builder: (ctx, setS) {
            return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
              _KajianPoster(url: k['posterUrl'] as String?),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: c.sand, borderRadius: Rad.rSm),
                  child: Text('${k['category']}'.toUpperCase(), style: context.t.caption.copyWith(color: c.ink)),
                ),
              ),
              const SizedBox(height: 8),
              Text('${k['title']}', style: context.t.heading),
              Text('${k['speaker']}', style: context.t.body.copyWith(color: c.inkMuted)),
              info(Icons.calendar_today_outlined, tanggalLengkap(d)),
              info(Icons.schedule_rounded, '${jam(d)} WIB sampai selesai'),
              info(Icons.place_outlined, '${k['place']}'),
              const SizedBox(height: 20),
              Text('Tentang kajian', style: context.t.title),
              const SizedBox(height: 4),
              Text('${k['summary']}', style: context.t.body),
              const SizedBox(height: 20),
              Panel(
                child: Row(children: [
                  Icon(on ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, color: c.brand),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Ingatkan saya', style: context.t.bodyStrong),
                    Text('Notifikasi 1 jam sebelum mulai', style: context.t.small.copyWith(color: c.inkMuted)),
                  ])),
                  Switch(
                    value: on,
                    onChanged: (_) async {
                      try {
                        final r = await context.read<Api>().post('/kajian/$id/remind');
                        await context.read<LocalReminders>().sync();
                        setS(() => on = r['reminded'] == true);
                      } catch (e) {
                        if (context.mounted) snack(context, errMsg(e));
                      }
                    },
                  ),
                ]),
              ),
              if (k['live'] == true) ...[
                const SizedBox(height: 16),
                PrimaryButton(label: 'Tonton siaran langsung', icon: Icons.play_circle_outline_rounded, onPressed: () => context.push('/cctv')),
              ],
            ]);
          });
        },
      ),
    );
  }
}
