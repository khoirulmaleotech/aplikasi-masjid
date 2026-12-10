import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../core/stores.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'shop.dart';

class MerchantScreen extends StatefulWidget {
  const MerchantScreen({super.key});
  @override
  State<MerchantScreen> createState() => _MerchantScreenState();
}

class _MerchantScreenState extends State<MerchantScreen> {
  String _tab = 'Pesanan';
  int _rev = 0;
  void _refresh() => setState(() => _rev++);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    if (!auth.isMerchant) return const _OpenShop();
    final c = context.c;
    final api = context.read<Api>();
    return Screen(
      title: 'Toko saya',
      onBack: () => context.canPop() ? context.pop() : context.go('/akun'),
      bottom: _tab == 'Produk'
          ? BottomAction(
              child: PrimaryButton(
                label: 'Tambah produk', icon: Icons.add_rounded,
                onPressed: () async {
                  await context.push('/merchant/produk');
                  _refresh();
                },
              ),
            )
          : null,
      child: Loader<Map<String, dynamic>>(
        key: ValueKey(_rev),
        load: () async => Map<String, dynamic>.from(await api.get('/merchant/me') as Map),
        builder: (ctx, me, reload) {
          final m = Map<String, dynamic>.from(me['merchant'] as Map);
          final open = m['open'] == true;
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
              Row(children: [
                Expanded(child: Text('${m['name']}'.toUpperCase() + (open ? ' · BUKA' : ' · TUTUP'), style: context.t.caption)),
                Switch(
                  value: open,
                  onChanged: (v) async {
                    try {
                      await api.patch('/merchant/me', {'open': v});
                      _refresh();
                    } catch (e) {
                      if (context.mounted) snack(context, errMsg(e));
                    }
                  },
                ),
              ]),
              Container(
                padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: c.brand, borderRadius: Rad.rLg),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('PENJUALAN ${bulanNama(DateTime.now().month).toUpperCase()}', style: context.t.caption.copyWith(color: c.onBrand.withValues(alpha: 0.85))),
                  const SizedBox(height: 4),
                  Text(rupiah(me['monthSales'] as num), style: context.t.heading.copyWith(color: c.onBrand)),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                for (final s in [('PESANAN BARU', me['newOrders']), ('PERLU DIANTAR', me['toDeliver']), ('PRODUK AKTIF', me['activeProducts'])])
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(right: 8), padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: c.surfaceRaised, borderRadius: Rad.rMd),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s.$2}', style: context.t.heading),
                        Text(s.$1, style: context.t.caption.copyWith(fontSize: 10)),
                      ]),
                    ),
                  ),
              ]),
              const SizedBox(height: 16),
              ChipRow(options: const ['Pesanan', 'Produk', 'Saldo'], selected: _tab, onSelect: (v) => setState(() => _tab = v), padding: EdgeInsets.zero),
              const SizedBox(height: 12),
              if (_tab == 'Pesanan') _Orders(api: api, onChanged: _refresh),
              if (_tab == 'Produk') _Products(api: api, onChanged: _refresh),
              if (_tab == 'Saldo')
                Panel(
                  color: c.sand,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const SectionLabel('Saldo dari pesanan selesai'),
                    const SizedBox(height: 4),
                    Text(rupiah(me['balance'] as num), style: context.t.heading),
                    const SizedBox(height: 8),
                    Text('Pencairan dilakukan pengurus DKM. Hubungi pengurus lewat Pusat Bantuan.', style: context.t.small),
                  ]),
                ),
            ]),
          );
        },
      ),
    );
  }
}

class _Orders extends StatelessWidget {
  const _Orders({required this.api, required this.onChanged});
  final Api api;
  final VoidCallback onChanged;

  Future<void> _act(BuildContext context, String id, String action) async {
    try {
      await api.patch('/merchant/orders/$id', {'action': action});
      onChanged();
    } catch (e) {
      if (context.mounted) snack(context, errMsg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder(
      future: api.get('/merchant/orders', query: {'status': 'paid,preparing,ready'}),
      builder: (ctx, snap) {
        if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
        if (snap.hasError) return ErrorView(message: errMsg(snap.error!), onRetry: onChanged);
        final items = ((snap.data as Map)['items'] as List).cast<Map>();
        if (items.isEmpty) return const EmptyView('Belum ada pesanan aktif', icon: Icons.receipt_long_outlined);
        return Column(children: [
          for (final o in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${o['buyerName']}', style: context.t.bodyStrong)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: o['status'] == 'paid' ? c.brown : c.sand, borderRadius: Rad.rSm),
                      child: Text({'paid': 'Baru', 'preparing': 'Disiapkan', 'ready': 'Siap diambil'}['${o['status']}']!, style: context.t.caption.copyWith(color: o['status'] == 'paid' ? c.onBrown : c.ink)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Text('${(o['items'] as List).map((i) => '${i['name']} × ${i['qty']}').join(', ')} · ${rupiah(o['subtotal'] as num)}', style: context.t.small),
                  Text(o['pickup'] == 'antar' ? 'Diantar ke rumah' : 'Ambil di masjid', style: context.t.small.copyWith(color: c.inkMuted)),
                  const SizedBox(height: 12),
                  if (o['status'] == 'paid')
                    Row(children: [
                      Expanded(child: OutlineButton2(label: 'Tolak', height: 44, onPressed: () => _act(context, '${o['id']}', 'reject'))),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: SizedBox(height: 44, child: PrimaryButton(label: 'Terima pesanan', onPressed: () => _act(context, '${o['id']}', 'accept')))),
                    ])
                  else if (o['status'] == 'preparing')
                    SizedBox(height: 44, child: PrimaryButton(label: 'Tandai siap diambil', onPressed: () => _act(context, '${o['id']}', 'ready')))
                  else
                    SizedBox(height: 44, child: OutlineButton2(label: 'Tandai selesai', height: 44, onPressed: () => _act(context, '${o['id']}', 'done'))),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}

class _Products extends StatelessWidget {
  const _Products({required this.api, required this.onChanged});
  final Api api;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder(
      future: api.get('/merchant/products'),
      builder: (ctx, snap) {
        if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
        if (snap.hasError) return ErrorView(message: errMsg(snap.error!), onRetry: onChanged);
        final items = ((snap.data as Map)['items'] as List).cast<Map>();
        if (items.isEmpty) return const EmptyView('Belum ada produk. Ketuk Tambah produk.', icon: Icons.inventory_2_outlined);
        return Column(children: [
          for (final p in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                borderRadius: Rad.rMd,
                onTap: () async {
                  await context.push('/merchant/produk', extra: Map<String, dynamic>.from(p));
                  onChanged();
                },
                child: Row(children: [
                  ProductImage(product: p, size: 56),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${p['name']}', style: context.t.bodyStrong),
                    Text('${rupiah(p['price'] as num)} · stok ${p['stock']}', style: context.t.small.copyWith(color: c.inkMuted)),
                  ])),
                  Switch(
                    value: p['active'] == true,
                    onChanged: (v) async {
                      try {
                        await api.patch('/merchant/products/${p['id']}', {'active': v});
                        onChanged();
                      } catch (e) {
                        if (context.mounted) snack(context, errMsg(e));
                      }
                    },
                  ),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}

class _OpenShop extends StatefulWidget {
  const _OpenShop();
  @override
  State<_OpenShop> createState() => _OpenShopState();
}

class _OpenShopState extends State<_OpenShop> {
  final _name = TextEditingController();
  bool _busy = false;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_name.text.trim().isEmpty) return snack(context, 'Nama toko wajib diisi');
    setState(() => _busy = true);
    try {
      await context.read<Api>().post('/merchant/register', {'name': _name.text.trim()});
      await context.read<AuthStore>().refresh();
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'Buka toko',
      child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
        Center(child: IconBox(icon: Icons.storefront_outlined, size: 72, radius: 16)),
        const SizedBox(height: 16),
        Text('Buka toko gratis', style: context.t.heading, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text('Jual makanan, busana muslim, buku, atau jasa kepada sesama jamaah Cluster Sevilla.', style: context.t.small.copyWith(color: c.inkMuted), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        AppField(label: 'Nama toko', controller: _name, hint: 'Contoh: Toko Barokah', maxLength: 60),
        const SizedBox(height: 24),
        PrimaryButton(label: 'Buka toko saya', onPressed: _open, loading: _busy),
      ]),
    );
  }
}

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key, this.existing});
  final Map<String, dynamic>? existing;
  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  static const _cats = ['Makanan', 'Busana Muslim', 'Buku', 'Perlengkapan Ibadah', 'Jasa'];
  late final _name = TextEditingController(text: widget.existing?['name'] as String?);
  late final _price = TextEditingController(text: widget.existing == null ? '' : '${widget.existing!['price']}');
  late final _stock = TextEditingController(text: widget.existing == null ? '' : '${widget.existing!['stock']}');
  late final _desc = TextEditingController(text: widget.existing?['description'] as String?);
  late String _cat = (widget.existing?['category'] as String?) ?? 'Makanan';
  late bool _masjid = ((widget.existing?['pickup'] as Map?)?['masjid'] ?? true) == true;
  late bool _antar = ((widget.existing?['pickup'] as Map?)?['antar'] ?? false) == true;
  Uint8List? _imageBytes;
  String? _imageMime;
  bool _busy = false;

  @override
  void dispose() {
    for (final x in [_name, _price, _stock, _desc]) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024, imageQuality: 80);
      if (f == null) return;
      final b = await f.readAsBytes();
      final lower = f.name.toLowerCase();
      setState(() {
        _imageBytes = b;
        _imageMime = lower.endsWith('.png') ? 'png' : (lower.endsWith('.webp') ? 'webp' : 'jpeg');
      });
    } catch (_) {
      if (mounted) snack(context, 'Tidak dapat membuka galeri');
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return snack(context, 'Nama produk wajib diisi');
    final price = int.tryParse(_price.text) ?? 0;
    if (price < 500) return snack(context, 'Isi harga produk');
    if (!_masjid && !_antar) return snack(context, 'Pilih minimal satu cara pengambilan');
    setState(() => _busy = true);
    final body = {
      'name': _name.text.trim(), 'price': price, 'stock': int.tryParse(_stock.text) ?? 0, 'category': _cat,
      'description': _desc.text.trim(), 'pickup': {'masjid': _masjid, 'antar': _antar},
      if (_imageBytes != null) 'image': 'data:image/$_imageMime;base64,${base64Encode(_imageBytes!)}',
    };
    try {
      final api = context.read<Api>();
      if (widget.existing == null) {
        await api.post('/merchant/products', body);
      } else {
        await api.patch('/merchant/products/${widget.existing!['id']}', body);
      }
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget pick(String t, String s, bool v, ValueChanged<bool> f) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            borderRadius: Rad.rMd, onTap: () => f(!v),
            child: Container(
              constraints: const BoxConstraints(minHeight: 60), padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.surface, borderRadius: Rad.rMd, border: Border.all(color: v ? c.brand : c.borderStrong, width: v ? 2 : 1.5)),
              child: Row(children: [
                Icon(v ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: v ? c.brand : c.borderStrong),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: context.t.bodyStrong), Text(s, style: context.t.small.copyWith(color: c.inkMuted))])),
              ]),
            ),
          ),
        );
    return Screen(
      title: widget.existing == null ? 'Tambah produk' : 'Ubah produk',
      bottom: BottomAction(child: PrimaryButton(label: 'Simpan produk', onPressed: _save, loading: _busy)),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        InkWell(
          borderRadius: Rad.rLg, onTap: _pick,
          child: Container(
            height: 160, alignment: Alignment.center,
            decoration: BoxDecoration(color: c.surfaceRaised, borderRadius: Rad.rLg, border: Border.all(color: c.borderStrong, width: 1.5)),
            child: _imageBytes != null
                ? ClipRRect(borderRadius: Rad.rLg, child: Image.memory(_imageBytes!, fit: BoxFit.cover, width: double.infinity, height: 160))
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo_outlined, color: c.brown, size: 32), const SizedBox(height: 8), Text(widget.existing?['imageUrl'] != null ? 'Ganti foto produk' : 'Tambah foto produk', style: context.t.smallStrong)]),
          ),
        ),
        const SizedBox(height: 16),
        AppField(label: 'Nama produk', controller: _name, maxLength: 80),
        const SizedBox(height: 16),
        const SectionLabel('Kategori'),
        const SizedBox(height: 8),
        ChipRow(options: _cats, selected: _cat, onSelect: (v) => setState(() => _cat = v), padding: EdgeInsets.zero),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: AppField(label: 'Harga (Rp)', controller: _price, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)])),
          const SizedBox(width: 12),
          Expanded(child: AppField(label: 'Stok', controller: _stock, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)])),
        ]),
        const SizedBox(height: 16),
        AppField(label: 'Deskripsi', controller: _desc, maxLines: 4, maxLength: 1000),
        const SizedBox(height: 16),
        const SectionLabel('Pengambilan'),
        const SizedBox(height: 8),
        pick('Ambil di masjid', 'Serambi depan', _masjid, (v) => setState(() => _masjid = v)),
        pick('Antar ke rumah', 'Satu cluster Sevilla', _antar, (v) => setState(() => _antar = v)),
      ]),
    );
  }
}
