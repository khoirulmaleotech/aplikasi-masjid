import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../core/pdf_export.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/payment_sheet.dart';

IconData categoryIcon(String? k) => switch (k) {
      'mosque' => Icons.mosque_outlined,
      'build' => Icons.construction_rounded,
      'bolt' => Icons.bolt_rounded,
      'family' => Icons.family_restroom_rounded,
      'book' => Icons.school_outlined,
      'quran' => Icons.menu_book_rounded,
      'star' => Icons.star_outline_rounded,
      'zakat' => Icons.balance_outlined,
      _ => Icons.volunteer_activism,
    };

class InfaqScreen extends StatelessWidget {
  const InfaqScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SafeArea(
      child: Loader<List>(
        load: () async => (await context.read<Api>().get('/infaq/categories'))['items'] as List,
        builder: (ctx, cats, reload) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
            Text('Infaq & Sedekah', style: context.t.heading),
            const SizedBox(height: 4),
            Text('Pilih keperluan, niatkan, dan bayar dalam hitungan detik.', style: context.t.small.copyWith(color: c.inkMuted)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: c.brand, borderRadius: Rad.rLg),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('INFAQ RUTIN', style: context.t.caption.copyWith(color: c.onBrand.withValues(alpha: 0.85))),
                const SizedBox(height: 4),
                Text("Atur infaq otomatis tiap Jum'at atau tiap bulan", style: context.t.title.copyWith(color: c.onBrand)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 44,
                  child: FilledButton(
                    onPressed: () => context.push('/infaq/rutin'),
                    style: FilledButton.styleFrom(backgroundColor: c.onBrand, foregroundColor: c.brand, shape: RoundedRectangleBorder(borderRadius: Rad.rMd)),
                    child: const Text('Atur sekarang', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 24),
            Text('Pilih keperluan', style: context.t.title),
            const SizedBox(height: 8),
            for (final k in cats.cast<Map>())
              MenuTile(
                icon: categoryIcon(k['icon'] as String?), title: '${k['name']}', subtitle: '${k['desc']}',
                onTap: () => context.push('/infaq/bayar', extra: {'categoryId': k['id']}),
              ),
            MenuTile(icon: categoryIcon('zakat'), title: 'Zakat & Fidyah', subtitle: 'Disalurkan oleh amil masjid', onTap: () => context.push('/infaq/zakat')),
            const SizedBox(height: 16),
            OutlineButton2(label: 'Riwayat infaq saya', icon: Icons.history_rounded, onPressed: () => context.push('/riwayat')),
          ]),
        ),
      ),
    );
  }
}

class InfaqPayScreen extends StatefulWidget {
  const InfaqPayScreen({super.key, required this.args});
  final Map<String, dynamic> args;
  @override
  State<InfaqPayScreen> createState() => _InfaqPayScreenState();
}

class _InfaqPayScreenState extends State<InfaqPayScreen> {
  static const _nominals = [20000, 50000, 100000, 250000];
  late String _categoryId = (widget.args['categoryId'] ?? 'umum') as String;
  final _custom = TextEditingController();
  late int _amt = (widget.args['amount'] as num?)?.toInt() ?? 100000;
  String _method = 'qris';
  bool _anon = false, _busy = false, _vaAvailable = false;
  List<Map<String, dynamic>> _cats = [];

  @override
  void initState() {
    super.initState();
    context.read<Api>().get('/infaq/categories').then((r) {
      if (mounted) setState(() => _cats = ((r['items'] as List).cast<Map>()).map((e) => Map<String, dynamic>.from(e)).toList());
    }).catchError((_) {});
    context.read<Api>().get('/config').then((r) {
      if (mounted) setState(() => _vaAvailable = (r['paymentMethods'] as List?)?.contains('va') == true);
    }).catchError((_) {});
    if (!_nominals.contains(_amt)) _custom.text = '$_amt';
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  String get _catName {
    if (widget.args['title'] != null) return widget.args['title'] as String;
    final f = _cats.where((x) => x['id'] == _categoryId);
    if (f.isNotEmpty) return f.first['name'] as String;
    return {'zakat': 'Zakat & Fidyah', 'jumat': "Infaq Jum'at Berkah"}[_categoryId] ?? 'Infaq';
  }

  Future<void> _pickCategory() async {
    final picked = await showModalBottomSheet<String>(
      context: context, constraints: const BoxConstraints(maxWidth: 480),
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
          Text('Ubah keperluan', style: context.t.title),
          for (final k in _cats) ListTile(title: Text('${k['name']}'), onTap: () => Navigator.pop(ctx, k['id'] as String)),
        ]),
      ),
    );
    if (picked != null) setState(() => _categoryId = picked);
  }

  Future<void> _pay() async {
    if (_amt < 1000) return snack(context, 'Nominal minimal Rp 1.000');
    setState(() => _busy = true);
    final api = context.read<Api>();
    try {
      final r = await api.post('/donations', {
        'categoryId': _categoryId, 'amount': _amt, 'method': _method, 'anonymous': _anon,
        if (widget.args['campaignId'] != null) 'campaignId': widget.args['campaignId'],
        if (widget.args['title'] != null) 'title': widget.args['title'],
      });
      if (!mounted) return;
      final status = await showPaymentSheet(context, payment: Map<String, dynamic>.from(r['payment'] as Map));
      if (!mounted) return;
      final id = (r['donation'] as Map)['id'];
      if (status == 'paid') {
        context.go('/infaq/sukses/$id');
      } else if (status == 'pending') {
        snack(context, 'Terima kasih. Infaq dicatat setelah DKM mengonfirmasi transfer.');
        context.go('/infaq');
      } else {
        snack(context, 'Pembayaran belum selesai');
      }
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget nominalBtn(int v) {
      final on = _amt == v && _custom.text.isEmpty;
      return Semantics(
        button: true, selected: on,
        child: InkWell(
          borderRadius: Rad.rMd,
          onTap: () => setState(() {
            _amt = v;
            _custom.clear();
          }),
          child: Container(
            height: 56, alignment: Alignment.center,
            decoration: BoxDecoration(color: c.surface, borderRadius: Rad.rMd, border: Border.all(color: on ? c.brand : c.borderStrong, width: on ? 2 : 1.5)),
            child: Text(rupiah(v), style: context.t.bodyStrong.copyWith(color: on ? c.brandDeep : c.ink, fontWeight: on ? FontWeight.w700 : FontWeight.w600)),
          ),
        ),
      );
    }

    Widget method(String id, String name, String note, IconData icon) {
      final on = _method == id;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: Rad.rMd, onTap: () => setState(() => _method = id),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: c.surface, borderRadius: Rad.rMd, border: Border.all(color: on ? c.brand : c.borderStrong, width: on ? 2 : 1.5)),
            child: Row(children: [
              Container(
                width: 22, height: 22,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? c.brand : c.borderStrong, width: on ? 7 : 2)),
              ),
              const SizedBox(width: 12),
              Icon(icon, color: c.brown),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: context.t.bodyStrong),
                Text(note, style: context.t.small.copyWith(color: c.inkMuted)),
              ])),
            ]),
          ),
        ),
      );
    }

    return Screen(
      title: 'Bayar infaq',
      bottom: BottomAction(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text('Total infaq', style: context.t.body.copyWith(color: c.inkMuted))),
            Text(rupiah(_amt), style: context.t.title),
          ]),
          const SizedBox(height: 12),
          PrimaryButton(label: 'Lanjut bayar', onPressed: _pay, loading: _busy),
        ]),
      ),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        Panel(
          child: Row(children: [
            Icon(categoryIcon(_cats.where((x) => x['id'] == _categoryId).map((x) => x['icon'] as String?).firstOrNull), color: c.brown),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionLabel('Keperluan'),
              Text(_catName, style: context.t.bodyStrong),
            ])),
            if (widget.args['campaignId'] == null && _cats.isNotEmpty) TextButton(onPressed: _pickCategory, child: Text('Ubah', style: context.t.smallStrong.copyWith(color: c.brand))),
          ]),
        ),
        const SizedBox(height: 20),
        Text('Nominal infaq', style: context.t.title),
        const SizedBox(height: 12),
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 3.2, children: [for (final v in _nominals) nominalBtn(v)]),
        const SizedBox(height: 12),
        AppField(
          label: 'Atau tulis nominal lain', controller: _custom, prefix: 'Rp ', keyboard: TextInputType.number, hint: '0',
          formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
          onChanged: (v) => setState(() => _amt = int.tryParse(v) ?? 0),
        ),
        const SizedBox(height: 24),
        Text('Metode pembayaran', style: context.t.title),
        const SizedBox(height: 12),
        method('qris', 'QRIS', 'GoPay, OVO, DANA, m-banking', Icons.qr_code_2_rounded),
        if (_vaAvailable) method('va', 'Virtual Account', 'BCA, Mandiri, BNI, BRI', Icons.account_balance_outlined),
        method('tf', 'Transfer ke rekening masjid', 'Konfirmasi manual oleh DKM', Icons.swap_horiz_rounded),
        InkWell(
          onTap: () => setState(() => _anon = !_anon),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              Icon(_anon ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: _anon ? c.brand : c.borderStrong, size: 26),
              const SizedBox(width: 12),
              Expanded(child: Text('Infaq sebagai hamba Allah (tanpa nama)', style: context.t.body)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class InfaqSuccessScreen extends StatelessWidget {
  const InfaqSuccessScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      body: SafeArea(
        child: Loader<Map<String, dynamic>>(
          load: () async => Map<String, dynamic>.from(await context.read<Api>().get('/donations/$id') as Map),
          builder: (ctx, r, _) {
            final d = Map<String, dynamic>.from(r['donation'] as Map);
            final paid = d['status'] == 'paid';
            Widget row(String k, String v) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(k, style: context.t.small.copyWith(color: c.inkMuted)),
                    const SizedBox(width: 16),
                    Expanded(child: Text(v, style: context.t.smallStrong, textAlign: TextAlign.right)),
                  ]),
                );
            return ListView(padding: const EdgeInsets.fromLTRB(24, 32, 24, 24), children: [
              Center(child: Container(width: 72, height: 72, decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle), child: Icon(paid ? Icons.check_rounded : Icons.hourglass_top_rounded, color: c.onBrand, size: 40))),
              const SizedBox(height: 16),
              Text(paid ? 'Jazakumullah khairan' : 'Menunggu pembayaran', style: context.t.heading, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(paid ? 'Infaq Anda sudah kami terima. Semoga menjadi amal jariyah.' : 'Infaq dicatat setelah pembayaran terkonfirmasi.', style: context.t.body.copyWith(color: c.inkMuted), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              Panel(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SectionLabel('Kuitansi infaq'),
                  const SizedBox(height: 4),
                  Text(rupiah(d['amount'] as num), style: context.t.heading),
                  const Divider(height: 24),
                  row('Keperluan', '${d['title']}'),
                  if (d['paidAt'] != null) row('Tanggal', tanggalJam(parseTime(d['paidAt'] as String))),
                  row('Metode', {'qris': 'QRIS', 'va': 'Virtual Account', 'tf': 'Transfer bank'}['${d['method']}'] ?? '${d['method']}'),
                  if (d['receiptNo'] != null) row('Nomor', '${d['receiptNo']}'),
                ]),
              ),
              const SizedBox(height: 20),
              if (paid) OutlineButton2(label: 'Unduh kuitansi (PDF)', icon: Icons.download_rounded, onPressed: () async {
                try {
                  await shareReceipt(d, '${r['donor']}');
                } catch (e) {
                  if (context.mounted) snack(context, 'Gagal membuat PDF');
                }
              }),
              const SizedBox(height: 12),
              PrimaryButton(label: 'Kembali ke beranda', onPressed: () => context.go('/beranda')),
            ]);
          },
        ),
      ),
    );
  }
}

class RecurringScreen extends StatefulWidget {
  const RecurringScreen({super.key});
  @override
  State<RecurringScreen> createState() => _RecurringScreenState();
}

class _RecurringScreenState extends State<RecurringScreen> {
  int _amt = 20000;
  String _schedule = 'jumat';
  bool _busy = false, _custom = false;
  final _ctl = TextEditingController();
  int _rev = 0;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_amt < 1000) return snack(context, 'Nominal minimal Rp 1.000');
    setState(() => _busy = true);
    try {
      await context.read<Api>().post('/infaq/recurring', {'amount': _amt, 'schedule': _schedule});
      if (!mounted) return;
      snack(context, 'Infaq rutin aktif. Pengingat dikirim sebelum tiap jadwal.');
      setState(() => _rev++);
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget chip(String label, bool on, VoidCallback f) => Expanded(
          child: InkWell(
            borderRadius: Rad.rMd, onTap: f,
            child: Container(
              height: 48, alignment: Alignment.center, margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: on ? c.brand : c.surface, borderRadius: Rad.rMd, border: Border.all(color: on ? c.brand : c.borderStrong, width: 1.5)),
              child: Text(label, style: context.t.smallStrong.copyWith(color: on ? c.onBrand : c.ink)),
            ),
          ),
        );
    Widget sched(String id, String t, String s) {
      final on = _schedule == id;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: Rad.rMd, onTap: () => setState(() => _schedule = id),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surface, borderRadius: Rad.rMd, border: Border.all(color: on ? c.brand : c.borderStrong, width: on ? 2 : 1.5)),
            child: Row(children: [
              Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? c.brand : c.borderStrong, width: on ? 7 : 2))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: context.t.bodyStrong), Text(s, style: context.t.small.copyWith(color: c.inkMuted))])),
            ]),
          ),
        ),
      );
    }

    return Screen(
      title: 'Infaq rutin',
      bottom: BottomAction(child: PrimaryButton(label: 'Aktifkan infaq rutin', onPressed: _save, loading: _busy)),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        Text('Atur infaq otomatis', style: context.t.heading),
        const SizedBox(height: 4),
        Text('Istiqomah berinfaq tanpa lupa. Bisa dihentikan kapan saja.', style: context.t.small.copyWith(color: c.inkMuted)),
        const SizedBox(height: 16),
        Loader<List>(
          key: ValueKey(_rev),
          load: () async => (await context.read<Api>().get('/infaq/recurring'))['items'] as List,
          builder: (ctx, items, reload) => Column(children: [
            for (final r in items.cast<Map>())
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Panel(
                  color: c.sand,
                  child: Row(children: [
                    Icon(Icons.autorenew_rounded, color: c.brown),
                    const SizedBox(width: 12),
                    Expanded(child: Text('${rupiah(r['amount'] as num)} · ${r['schedule'] == 'jumat' ? "tiap Jum'at" : 'tiap tanggal 1'}', style: context.t.bodyStrong)),
                    TextButton(
                      onPressed: () async {
                        try {
                          await context.read<Api>().delete('/infaq/recurring/${r['id']}');
                          setState(() => _rev++);
                        } catch (e) {
                          if (context.mounted) snack(context, errMsg(e));
                        }
                      },
                      child: Text('Hentikan', style: context.t.smallStrong.copyWith(color: c.brown)),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
        const SectionLabel('Keperluan'),
        const SizedBox(height: 8),
        Panel(outlined: true, child: Row(children: [Icon(Icons.star_outline_rounded, color: c.brown), const SizedBox(width: 12), Expanded(child: Text("Infaq Jum'at Berkah", style: context.t.bodyStrong))])),
        const SizedBox(height: 20),
        const SectionLabel('Nominal'),
        const SizedBox(height: 8),
        Row(children: [
          for (final v in [10000, 20000, 50000]) chip('${v ~/ 1000} rb', !_custom && _amt == v, () => setState(() {
                _amt = v;
                _custom = false;
                _ctl.clear();
              })),
          chip('Lainnya', _custom, () => setState(() => _custom = true)),
        ]),
        if (_custom) ...[
          const SizedBox(height: 12),
          AppField(label: 'Nominal lain', controller: _ctl, prefix: 'Rp ', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)], onChanged: (v) => setState(() => _amt = int.tryParse(v) ?? 0)),
        ],
        const SizedBox(height: 20),
        const SectionLabel('Jadwal'),
        const SizedBox(height: 8),
        sched('jumat', "Tiap hari Jum'at", "Otomatis sebelum sholat Jum'at"),
        sched('bulanan', 'Tiap tanggal 1', 'Setiap awal bulan'),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: 20, color: c.inkMuted),
          const SizedBox(width: 8),
          Expanded(child: Text('Pembayaran lewat QRIS. Pengingat dikirim ke WhatsApp sebelum tiap jadwal.', style: context.t.small.copyWith(color: c.inkMuted))),
        ]),
      ]),
    );
  }
}

class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});
  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends State<ZakatScreen> {
  String _tab = 'Zakat fitrah';
  int _people = 4, _days = 30, _fidyahPeople = 1;
  String _form = 'uang';
  final _wealth = TextEditingController();

  @override
  void dispose() {
    _wealth.dispose();
    super.dispose();
  }

  void _go(int amount, String title) {
    if (amount < 1000) return snack(context, 'Nominal belum valid');
    context.push('/infaq/bayar', extra: {'categoryId': 'zakat', 'amount': amount, 'title': title});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'Zakat & fidyah',
      child: Loader<Map<String, dynamic>>(
        load: () async => Map<String, dynamic>.from(await context.read<Api>().get('/zakat/config') as Map),
        builder: (ctx, cfg, _) {
          final fitrah = (cfg['fitrahPerPerson'] as num).toInt();
          final fidyah = (cfg['fidyahPerDay'] as num).toInt();
          final nisab = ((cfg['goldPricePerGram'] as num) * (cfg['nisabGoldGrams'] as num)).toInt();
          final wealth = int.tryParse(_wealth.text) ?? 0;
          final mal = wealth >= nisab ? (wealth * 0.025).round() : 0;
          Widget bigRow(String k, String v) => Row(children: [Expanded(child: Text(k, style: context.t.body)), Text(v, style: context.t.title)]);
          final Widget body;
          int amount;
          String title;
          if (_tab == 'Zakat fitrah') {
            amount = _people * fitrah;
            title = 'Zakat fitrah ($_people jiwa)';
            body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Hitung zakat fitrah', style: context.t.heading),
              Text('Disalurkan oleh amil masjid kepada yang berhak.', style: context.t.small.copyWith(color: c.inkMuted)),
              const SizedBox(height: 20),
              Row(children: [Expanded(child: Text('Jumlah jiwa', style: context.t.bodyStrong)), Qty(value: _people, max: 50, onChanged: (v) => setState(() => _people = v))]),
              const SizedBox(height: 20),
              const SectionLabel('Bentuk zakat'),
              const SizedBox(height: 8),
              for (final f in [('uang', 'Uang', 'Mengikuti nominal yang ditetapkan amil'), ('beras', 'Beras', 'Diantar ke serambi masjid')])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: Rad.rMd, onTap: () => setState(() => _form = f.$1),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 64), padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: c.surface, borderRadius: Rad.rMd, border: Border.all(color: _form == f.$1 ? c.brand : c.borderStrong, width: _form == f.$1 ? 2 : 1.5)),
                      child: Row(children: [
                        Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _form == f.$1 ? c.brand : c.borderStrong, width: _form == f.$1 ? 7 : 2))),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(f.$2, style: context.t.bodyStrong), Text(f.$3, style: context.t.small.copyWith(color: c.inkMuted))])),
                      ]),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Panel(
                color: c.sand,
                child: Column(children: [
                  Row(children: [Expanded(child: Text('$_people jiwa × ${rupiah(fitrah)}', style: context.t.small)), Text(rupiah(amount), style: context.t.smallStrong)]),
                  const Divider(height: 20),
                  bigRow('Total zakat', rupiah(amount)),
                ]),
              ),
              const SizedBox(height: 8),
              Text(_form == 'beras' ? 'Setara ${(_people * (cfg['fitrahRiceKg'] as num)).toStringAsFixed(1)} kg beras. Nominal contoh; angka resmi mengikuti pengumuman amil.' : 'Nominal contoh; angka resmi mengikuti pengumuman amil.', style: context.t.small.copyWith(color: c.inkMuted)),
            ]);
          } else if (_tab == 'Zakat mal') {
            amount = mal;
            title = 'Zakat mal';
            body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Hitung zakat mal', style: context.t.heading),
              Text('2,5% dari harta yang tersimpan satu tahun dan mencapai nisab.', style: context.t.small.copyWith(color: c.inkMuted)),
              const SizedBox(height: 20),
              AppField(label: 'Total harta (tabungan, emas, dll.)', controller: _wealth, prefix: 'Rp ', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(13)], onChanged: (_) => setState(() {})),
              const SizedBox(height: 12),
              Text('Nisab saat ini ${rupiah(nisab)} (${cfg['nisabGoldGrams']} gram emas).', style: context.t.small.copyWith(color: c.inkMuted)),
              const SizedBox(height: 12),
              Panel(color: c.sand, child: bigRow('Zakat mal', rupiah(mal))),
              if (wealth > 0 && mal == 0) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Harta belum mencapai nisab, belum wajib zakat mal.', style: context.t.small.copyWith(color: c.brown))),
            ]);
          } else {
            amount = _fidyahPeople * _days * fidyah;
            title = 'Fidyah ($_fidyahPeople orang, $_days hari)';
            body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Hitung fidyah', style: context.t.heading),
              Text('Untuk yang tidak mampu berpuasa. ${rupiah(fidyah)} per hari per orang.', style: context.t.small.copyWith(color: c.inkMuted)),
              const SizedBox(height: 20),
              Row(children: [Expanded(child: Text('Jumlah orang', style: context.t.bodyStrong)), Qty(value: _fidyahPeople, max: 20, onChanged: (v) => setState(() => _fidyahPeople = v))]),
              const SizedBox(height: 12),
              Row(children: [Expanded(child: Text('Jumlah hari', style: context.t.bodyStrong)), Qty(value: _days, max: 60, onChanged: (v) => setState(() => _days = v))]),
              const SizedBox(height: 16),
              Panel(color: c.sand, child: bigRow('Total fidyah', rupiah(amount))),
            ]);
          }
          return Column(children: [
            ChipRow(options: const ['Zakat fitrah', 'Zakat mal', 'Fidyah'], selected: _tab, onSelect: (v) => setState(() => _tab = v)),
            Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [body])),
            BottomAction(child: PrimaryButton(label: 'Lanjut bayar', onPressed: amount > 0 ? () => _go(amount, title) : null)),
          ]);
        },
      ),
    );
  }
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const _filters = {'Semua': 'all', 'Infaq Umum': 'umum', 'Pembangunan': 'pembangunan', 'Yatim': 'yatim', 'Wakaf': 'wakaf'};
  String _f = 'Semua';
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'Riwayat infaq',
      child: Loader<Map<String, dynamic>>(
        key: ValueKey(_f),
        load: () async => Map<String, dynamic>.from(await context.read<Api>().get('/donations', query: {'category': _filters[_f]}) as Map),
        builder: (ctx, r, reload) {
          final items = (r['items'] as List).cast<Map>();
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: c.brown, borderRadius: Rad.rLg),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('TOTAL INFAQ ANDA TAHUN ${r['year']}', style: context.t.caption.copyWith(color: c.onBrown.withValues(alpha: 0.85))),
                    const SizedBox(height: 4),
                    Text(rupiah(r['yearTotal'] as num), style: context.t.heading.copyWith(color: c.onBrown)),
                    Text('${r['yearCount']} kali berinfaq', style: context.t.small.copyWith(color: c.onBrown)),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              ChipRow(options: _filters.keys.toList(), selected: _f, onSelect: (v) => setState(() => _f = v)),
              const SizedBox(height: 8),
              if (items.isEmpty) const EmptyView('Belum ada riwayat infaq', icon: Icons.receipt_long_outlined),
              for (final d in items)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: InkWell(
                    onTap: () async {
                      if (d['status'] == 'paid') {
                        context.push('/infaq/sukses/${d['id']}');
                        return;
                      }
                      try {
                        final result = await context.read<Api>().get('/payments/${d['ref']}');
                        if (!context.mounted) return;
                        await showPaymentSheet(context, payment: Map<String, dynamic>.from(result['payment'] as Map));
                        if (context.mounted) reload();
                      } catch (e) {
                        if (context.mounted) snack(context, errMsg(e));
                      }
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 72), padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
                      child: Row(children: [
                        const IconBox(icon: Icons.volunteer_activism),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${d['title']}', style: context.t.bodyStrong),
                          Text('${tanggalPendek(parseTime((d['paidAt'] ?? d['createdAt']) as String))} · ${d['status'] == 'paid' ? 'Lunas' : 'Menunggu pembayaran'} · ${{'qris': 'QRIS', 'va': 'Virtual Account', 'tf': 'Transfer bank'}['${d['method']}']}', style: context.t.small.copyWith(color: c.inkMuted)),
                        ])),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(rupiah(d['amount'] as num), style: context.t.bodyStrong),
                          Text(d['status'] == 'paid' ? 'Kuitansi' : 'Lanjutkan', style: context.t.small.copyWith(color: c.brand, fontWeight: FontWeight.w600)),
                        ]),
                      ]),
                    ),
                  ),
                ),
            ]),
          );
        },
      ),
    );
  }
}
