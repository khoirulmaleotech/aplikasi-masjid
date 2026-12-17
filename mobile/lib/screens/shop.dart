import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/api.dart';
import '../core/config.dart';
import '../core/format.dart';
import '../core/stores.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/payment_sheet.dart';

IconData productIcon(String? cat) => switch (cat) {
      'Makanan' => Icons.restaurant_outlined,
      'Busana Muslim' => Icons.checkroom_rounded,
      'Buku' => Icons.auto_stories_outlined,
      'Perlengkapan Ibadah' => Icons.mosque_outlined,
      'Jasa' => Icons.handyman_outlined,
      _ => Icons.shopping_bag_outlined,
    };

/// Foto produk dari server, atau ikon kategori bila belum ada foto.
class ProductImage extends StatelessWidget {
  const ProductImage({super.key, required this.product, this.size, this.radius = 8});
  final Map product;
  final double? size;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final url = product['imageUrl'] as String?;
    final origin = apiOrigin(context.read<Api>().baseUrl);
    Widget fallback() => Center(child: Icon(productIcon(product['category'] as String?), color: c.brown, size: (size ?? 80) * 0.4));
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size, height: size, color: c.sand,
        child: url == null ? fallback() : Image.network('$origin$url', fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback()),
      ),
    );
  }
}

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});
  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  static const _cats = ['Semua', 'Makanan', 'Busana Muslim', 'Buku', 'Perlengkapan Ibadah', 'Jasa'];
  String _cat = 'Semua';
  String _q = '';
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cart = context.watch<CartStore>();
    final isMerchant = context.watch<AuthStore>().isMerchant;
    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Toko Jamaah', style: context.t.heading),
              Text('Belanja dari sesama warga Sevilla', style: context.t.small.copyWith(color: c.inkMuted)),
            ])),
            Semantics(
              button: true, label: 'Keranjang, ${cart.count} barang',
              child: InkWell(
                borderRadius: Rad.rMd, onTap: () => context.push('/keranjang'),
                child: Container(
                  width: 44, height: 44, alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: Rad.rMd, border: Border.all(color: c.borderStrong, width: 1.5)),
                  child: Stack(clipBehavior: Clip.none, children: [
                    Icon(Icons.shopping_cart_outlined, color: c.ink),
                    if (cart.count > 0)
                      Positioned(
                        right: -8, top: -8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5), constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                          decoration: BoxDecoration(color: c.brown, borderRadius: BorderRadius.circular(9)),
                          child: Text('${cart.count}', style: TextStyle(color: c.onBrown, fontSize: 11, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _search, textInputAction: TextInputAction.search, style: context.t.body,
            onSubmitted: (v) => setState(() => _q = v.trim()),
            decoration: InputDecoration(
              hintText: 'Cari produk atau toko', hintStyle: context.t.body.copyWith(color: c.inkMuted),
              prefixIcon: Icon(Icons.search_rounded, color: c.inkMuted),
              suffixIcon: _q.isEmpty ? null : IconButton(tooltip: 'Hapus pencarian', icon: const Icon(Icons.close_rounded), onPressed: () => setState(() { _q = ''; _search.clear(); })),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              enabledBorder: OutlineInputBorder(borderRadius: Rad.rMd, borderSide: BorderSide(color: c.borderStrong, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: Rad.rMd, borderSide: BorderSide(color: c.focus, width: 2)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ChipRow(options: _cats, selected: _cat, onSelect: (v) => setState(() => _cat = v)),
        const SizedBox(height: 8),
        Expanded(
          child: Loader<List>(
            key: ValueKey('$_cat|$_q'),
            load: () async => (await context.read<Api>().get('/shop/products', query: {'category': _cat, 'q': _q}))['items'] as List,
            builder: (ctx, items, reload) => RefreshIndicator(
              onRefresh: reload,
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                if (!isMerchant)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Panel(
                      color: c.sand,
                      child: Row(children: [
                        const Icon(Icons.store_mall_directory_outlined, size: 28),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Punya usaha di rumah?', style: context.t.bodyStrong),
                          Text('Buka toko gratis untuk jamaah.', style: context.t.small),
                        ])),
                        TextButton(onPressed: () => context.push('/merchant'), child: Text('Daftar', style: context.t.smallStrong.copyWith(color: c.brandDeep))),
                      ]),
                    ),
                  ),
                if (items.isEmpty) const EmptyView('Produk tidak ditemukan', icon: Icons.search_off_rounded),
                GridView.builder(
                  shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: items.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.72),
                  itemBuilder: (_, i) {
                    final p = items[i] as Map;
                    return InkWell(
                      borderRadius: Rad.rMd, onTap: () => context.push('/produk/${p['id']}'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: SizedBox(width: double.infinity, child: ProductImage(product: p, radius: 12))),
                        const SizedBox(height: 8),
                        Text('${p['name']}', style: context.t.bodyStrong, maxLines: 2, overflow: TextOverflow.ellipsis),
                        Text('${(p['merchant'] as Map?)?['name'] ?? ''}', style: context.t.small.copyWith(color: c.inkMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(rupiah(p['price'] as num), style: context.t.bodyStrong.copyWith(color: c.brand)),
                      ]),
                    );
                  },
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.id});
  final String id;
  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  int _qty = 1;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cart = context.watch<CartStore>();
    return Screen(
      title: 'Detail produk',
      actions: [
        InkWell(
          borderRadius: Rad.rMd, onTap: () => context.push('/keranjang'),
          child: Container(
            width: 44, height: 44, alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: Rad.rMd, border: Border.all(color: c.borderStrong, width: 1.5)),
            child: Badge(isLabelVisible: cart.count > 0, label: Text('${cart.count}'), child: Icon(Icons.shopping_cart_outlined, color: c.ink)),
          ),
        ),
      ],
      child: Loader<Map<String, dynamic>>(
        load: () async => Map<String, dynamic>.from(await context.read<Api>().get('/shop/products/${widget.id}') as Map),
        builder: (ctx, p, _) {
          final m = (p['merchant'] as Map?) ?? {};
          final pickup = (p['pickup'] as Map?) ?? {};
          final stock = (p['stock'] as num).toInt();
          return Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
                AspectRatio(aspectRatio: 1.2, child: ProductImage(product: p, radius: 16)),
                const SizedBox(height: 16),
                Text(rupiah(p['price'] as num), style: context.t.heading.copyWith(color: c.brand)),
                Text('${p['name']}', style: context.t.title),
                const SizedBox(height: 4),
                Text(stock > 0 ? 'Stok tersedia ($stock)' : 'Stok habis', style: context.t.small.copyWith(color: stock > 0 ? c.inkMuted : c.brown)),
                const SizedBox(height: 16),
                Panel(
                  child: Row(children: [
                    Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: c.brown, shape: BoxShape.circle), child: Text('${m['name'] ?? '?'}'.replaceFirst('Toko ', '').characters.first.toUpperCase(), style: context.t.title.copyWith(color: c.onBrown))),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m['name']}', style: context.t.bodyStrong),
                      Text('Cluster Sevilla BSD${(m['block'] ?? '').toString().isEmpty ? '' : ' · Blok ${m['block']}'}', style: context.t.small.copyWith(color: c.inkMuted)),
                    ])),
                  ]),
                ),
                const SizedBox(height: 20),
                Text('Deskripsi', style: context.t.title),
                const SizedBox(height: 4),
                Text('${p['description']}'.isEmpty ? 'Belum ada deskripsi.' : '${p['description']}', style: context.t.body),
                const SizedBox(height: 20),
                Text('Pengambilan', style: context.t.title),
                if (pickup['masjid'] == true) ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.mosque_outlined, color: c.brown), title: const Text('Ambil di masjid'), trailing: Text('Gratis', style: context.t.bodyStrong)),
                if (pickup['antar'] == true) ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.delivery_dining_outlined, color: c.brown), title: const Text('Antar ke rumah (satu cluster)'), trailing: Text('Rp 5.000', style: context.t.bodyStrong)),
              ]),
            ),
            BottomAction(
              child: Row(children: [
                Qty(value: _qty, max: stock < 1 ? 1 : stock, onChanged: (v) => setState(() => _qty = v)),
                const SizedBox(width: 16),
                Expanded(
                  child: PrimaryButton(
                    label: stock > 0 ? 'Tambah ke keranjang' : 'Stok habis',
                    onPressed: stock > 0 ? () {
                      context.read<CartStore>().add(p, _qty);
                      snack(context, 'Ditambahkan ke keranjang');
                    } : null,
                  ),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  String _pickup = 'masjid', _method = 'qris';
  bool _round = false, _busy = false, _vaAvailable = false;
  static const _methods = {'qris': 'QRIS', 'va': 'Virtual Account', 'tf': 'Transfer ke rekening masjid'};

  @override
  void initState() {
    super.initState();
    context.read<Api>().get('/config').then((r) {
      if (mounted) setState(() => _vaAvailable = (r['paymentMethods'] as List?)?.contains('va') == true);
    }).catchError((_) {});
  }

  Future<void> _pay() async {
    final cart = context.read<CartStore>();
    final api = context.read<Api>();
    setState(() => _busy = true);
    try {
      final r = await api.post('/shop/orders', {
        'items': [for (final i in cart.items) {'productId': i.id, 'qty': i.qty}],
        'pickup': _pickup, 'method': _method, 'roundUp': _round,
      });
      if (!mounted) return;
      final pay = Map<String, dynamic>.from(r['payment'] as Map);
      final status = await showPaymentSheet(context, payment: pay);
      if (!mounted) return;
      if (status == 'paid' || status == 'pending' || (pay['instructions'] as Map)['type'] == 'checkout') {
        cart.clear();
        if (status == 'pending') snack(context, 'Pesanan diproses setelah transfer dikonfirmasi DKM');
        if (status == null) snack(context, 'Pembayaran DOKU masih menunggu. Lanjutkan dari Pesanan saya.');
        context.go('/pesanan');
      } else {
        try { await api.post('/payments/${pay['ref']}/cancel'); } catch (_) {}
        if (mounted) snack(context, 'Pembayaran dibatalkan, keranjang dipertahankan');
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
    final cart = context.watch<CartStore>();
    if (cart.items.isEmpty) {
      return Screen(title: 'Keranjang', child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const EmptyView('Keranjang masih kosong', icon: Icons.shopping_cart_outlined),
        SizedBox(width: 200, child: PrimaryButton(label: 'Belanja sekarang', onPressed: () => context.go('/toko'))),
      ])));
    }
    final byShop = <String, List<CartItem>>{};
    for (final i in cart.items) {
      byShop.putIfAbsent('${(i.product['merchant'] as Map?)?['name'] ?? 'Toko'}', () => []).add(i);
    }
    final sub = cart.subtotal;
    final fee = _pickup == 'antar' ? 5000 * byShop.length : 0;
    final base = sub + fee;
    final round = _round ? (5000 - base % 5000) % 5000 : 0;
    final total = base + round;
    Widget choice(String id, String t, String s, IconData ic, String trailing) {
      final on = _pickup == id;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: Rad.rMd, onTap: () => setState(() => _pickup = id),
          child: Container(
            padding: const EdgeInsets.all(12), constraints: const BoxConstraints(minHeight: 64),
            decoration: BoxDecoration(color: c.surface, borderRadius: Rad.rMd, border: Border.all(color: on ? c.brand : c.borderStrong, width: on ? 2 : 1.5)),
            child: Row(children: [
              Icon(ic, color: c.brown), const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: context.t.bodyStrong), Text(s, style: context.t.small.copyWith(color: c.inkMuted))])),
              Text(trailing, style: context.t.smallStrong),
            ]),
          ),
        ),
      );
    }

    return Screen(
      title: 'Keranjang',
      bottom: BottomAction(child: PrimaryButton(label: 'Bayar pesanan · ${rupiah(total)}', onPressed: _pay, loading: _busy)),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        for (final e in byShop.entries) ...[
          Row(children: [Icon(Icons.storefront_outlined, color: c.brown, size: 20), const SizedBox(width: 8), Text(e.key, style: context.t.bodyStrong)]),
          const SizedBox(height: 8),
          for (final i in e.value)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                ProductImage(product: i.product, size: 64),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${i.product['name']}', style: context.t.bodyStrong, maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text(rupiah(i.price * i.qty), style: context.t.small.copyWith(color: c.brand, fontWeight: FontWeight.w700)),
                ])),
                Qty(value: i.qty, min: 0, max: ((i.product['stock'] as num?)?.toInt() ?? 99).clamp(1, 99), onChanged: (v) => cart.setQty(i.id, v)),
              ]),
            ),
          const SizedBox(height: 8),
        ],
        const SectionLabel('Pengambilan'),
        const SizedBox(height: 8),
        choice('masjid', 'Ambil di masjid', "Serambi depan, Jum'at ba'da sholat", Icons.mosque_outlined, 'Gratis'),
        choice('antar', 'Antar ke rumah', 'Satu cluster Sevilla, per toko', Icons.delivery_dining_outlined, 'Rp 5.000'),
        const SizedBox(height: 12),
        const SectionLabel('Pembayaran'),
        const SizedBox(height: 8),
        Panel(
          outlined: true,
          child: Row(children: [
            Icon(Icons.qr_code_2_rounded, color: c.brown), const SizedBox(width: 12),
            Expanded(child: Text(_methods[_method]!, style: context.t.bodyStrong)),
            TextButton(
              onPressed: () async {
                final v = await showModalBottomSheet<String>(
                  context: context, constraints: const BoxConstraints(maxWidth: 480),
                  builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [for (final e in _methods.entries) if (e.key != 'va' || _vaAvailable) ListTile(title: Text(e.value), onTap: () => Navigator.pop(ctx, e.key))])),
                );
                if (v != null) setState(() => _method = v);
              },
              child: Text('Ganti', style: context.t.smallStrong.copyWith(color: c.brand)),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [Expanded(child: Text('Subtotal (${cart.count} barang)', style: context.t.body.copyWith(color: c.inkMuted))), Text(rupiah(sub), style: context.t.body)]),
        const SizedBox(height: 4),
        Row(children: [Expanded(child: Text('Biaya pengambilan', style: context.t.body.copyWith(color: c.inkMuted))), Text(fee == 0 ? 'Gratis' : rupiah(fee), style: context.t.body)]),
        const Divider(height: 24),
        Row(children: [Expanded(child: Text('Total', style: context.t.bodyStrong)), Text(rupiah(base), style: context.t.title)]),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => setState(() => _round = !_round),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.sand, borderRadius: Rad.rMd),
            child: Row(children: [
              Icon(_round ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: _round ? c.brand : c.borderStrong),
              const SizedBox(width: 12),
              Expanded(child: Text(round > 0 || !_round ? 'Bulatkan ke atas untuk infaq masjid${_round && round > 0 ? ' (+${rupiah(round)})' : ''}' : 'Total sudah bulat, terima kasih', style: context.t.small)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});
  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

const orderSteps = ['Dibayar', 'Disiapkan', 'Siap diambil', 'Selesai'];
int orderStep(String s) => switch (s) { 'paid' => 0, 'preparing' => 1, 'ready' => 2, 'done' => 3, _ => 0 };

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  String _tab = 'Diproses';
  int _rev = 0;
  bool _match(String s) => switch (_tab) {
        'Diproses' => s == 'pending_payment' || s == 'paid' || s == 'preparing',
        'Siap diambil' => s == 'ready',
        _ => s == 'done' || s == 'rejected',
      };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      title: 'Pesanan saya',
      onBack: () => context.canPop() ? context.pop() : context.go('/toko'),
      child: Column(children: [
        ChipRow(options: const ['Diproses', 'Siap diambil', 'Selesai'], selected: _tab, onSelect: (v) => setState(() => _tab = v)),
        const SizedBox(height: 8),
        Expanded(
          child: Loader<List>(
            key: ValueKey(_rev),
            load: () async => (await context.read<Api>().get('/shop/orders'))['items'] as List,
            builder: (ctx, all, reload) {
              final items = all.cast<Map>().where((o) => _match('${o['status']}')).toList();
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
                  if (items.isEmpty) const EmptyView('Belum ada pesanan di sini', icon: Icons.receipt_long_outlined),
                  for (final o in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Panel(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Icon(Icons.storefront_outlined, color: c.brown, size: 20), const SizedBox(width: 8),
                            Expanded(child: Text('${(o['merchant'] as Map?)?['name']}', style: context.t.bodyStrong)),
                            Text('#${o['no']}', style: context.t.caption),
                          ]),
                          const SizedBox(height: 8),
                          Text('${(o['items'] as List).map((i) => '${i['name']} × ${i['qty']}').join(', ')} · ${rupiah(o['total'] as num)}', style: context.t.small),
                          const SizedBox(height: 12),
                          if (o['status'] == 'pending_payment')
                            Text('Menunggu pembayaran DOKU', style: context.t.small.copyWith(color: c.brown, fontWeight: FontWeight.w600))
                          else if (o['status'] == 'rejected')
                            Text('Ditolak penjual. Hubungi pengurus DKM untuk pengembalian dana.', style: context.t.small.copyWith(color: c.brown, fontWeight: FontWeight.w600))
                          else
                            _Stepper(step: orderStep('${o['status']}')),
                          if (o['status'] == 'pending_payment') ...[
                            const SizedBox(height: 12),
                            OutlineButton2(label: 'Lanjutkan pembayaran', onPressed: () async {
                              try {
                                final result = await context.read<Api>().get('/payments/${o['paymentRef']}');
                                if (!context.mounted) return;
                                await showPaymentSheet(context, payment: Map<String, dynamic>.from(result['payment'] as Map));
                                if (context.mounted) setState(() => _rev++);
                              } catch (e) {
                                if (context.mounted) snack(context, errMsg(e));
                              }
                            }),
                          ],
                          if (o['status'] == 'ready') ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 44,
                              child: OutlineButton2(
                                label: 'Pesanan sudah saya terima', height: 44,
                                onPressed: () async {
                                  try {
                                    await context.read<Api>().post('/shop/orders/${o['id']}/complete');
                                    setState(() => _rev++);
                                  } catch (e) {
                                    if (context.mounted) snack(context, errMsg(e));
                                  }
                                },
                              ),
                            ),
                          ],
                        ]),
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlineButton2(label: 'Belanja lagi', icon: Icons.storefront_outlined, onPressed: () => context.go('/toko')),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.step});
  final int step;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(children: [
      for (var i = 0; i < orderSteps.length; i++) ...[
        Expanded(
          child: Column(children: [
            Row(children: [
              Expanded(child: Container(height: 3, color: i == 0 ? Colors.transparent : (i <= step ? c.brand : c.border))),
              Container(width: 16, height: 16, decoration: BoxDecoration(shape: BoxShape.circle, color: i <= step ? c.brand : c.surface, border: Border.all(color: i <= step ? c.brand : c.borderStrong, width: 2)), child: i <= step ? Icon(Icons.check, size: 10, color: c.onBrand) : null),
              Expanded(child: Container(height: 3, color: i == orderSteps.length - 1 ? Colors.transparent : (i < step ? c.brand : c.border))),
            ]),
            const SizedBox(height: 4),
            Text(orderSteps[i], style: TextStyle(fontSize: 11, fontWeight: i == step ? FontWeight.w700 : FontWeight.w500, color: i <= step ? c.ink : c.inkMuted), textAlign: TextAlign.center),
          ]),
        ),
      ],
    ]);
  }
}
