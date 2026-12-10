import 'dart:math' as math;
import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/api.dart';
import '../theme/tokens.dart';

void snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

String errMsg(Object e) => e is ApiException ? e.message : 'Terjadi kesalahan. Coba lagi.';

/// Ornamen bintang delapan sudut: dua persegi, satu diputar 45°.
class StarMotif extends StatelessWidget {
  const StarMotif({super.key, required this.size, required this.color});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final inner = size - 68;
    return ExcludeSemantics(
      child: SizedBox(
        width: size, height: size,
        child: Stack(alignment: Alignment.center, children: [
          Container(width: inner, height: inner, color: color),
          Transform.rotate(angle: math.pi / 4, child: Container(width: inner, height: inner, color: color)),
        ]),
      ),
    );
  }
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 48});
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset('assets/images/logo.png', width: size, height: size, semanticLabel: 'Logo Masjid Saifillah, Cluster Sevilla BSD');
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.loading = false, this.icon, this.brown = false});
  final String label;
  final VoidCallback? onPressed;
  final bool loading, brown;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final bg = brown ? c.brown : c.brand;
    final fg = brown ? c.onBrown : c.onBrand;
    final enabled = onPressed != null && !loading;
    return SizedBox(
      height: 52, width: double.infinity,
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          backgroundColor: bg, foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: 0.5), disabledForegroundColor: fg.withValues(alpha: 0.8),
          shape: RoundedRectangleBorder(borderRadius: Rad.rMd),
        ),
        child: loading
            ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
            : Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                Flexible(child: Text(label, style: context.t.bodyStrong.copyWith(color: fg), textAlign: TextAlign.center)),
              ]),
      ),
    );
  }
}

class OutlineButton2 extends StatelessWidget {
  const OutlineButton2({super.key, required this.label, required this.onPressed, this.icon, this.height = 52});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: height, width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink, side: BorderSide(color: c.borderStrong, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: Rad.rMd),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(child: Text(label, style: context.t.bodyStrong, textAlign: TextAlign.center)),
        ]),
      ),
    );
  }
}

class AppField extends StatelessWidget {
  const AppField({
    super.key, required this.label, this.controller, this.hint, this.obscure = false, this.keyboard, this.maxLines = 1,
    this.prefix, this.onChanged, this.maxLength, this.formatters, this.enabled = true, this.textInputAction,
  });
  final String label;
  final TextEditingController? controller;
  final String? hint, prefix;
  final bool obscure, enabled;
  final TextInputType? keyboard;
  final int maxLines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? formatters;
  final TextInputAction? textInputAction;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    OutlineInputBorder b(Color col, double w) => OutlineInputBorder(borderRadius: Rad.rSm, borderSide: BorderSide(color: col, width: w));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: context.t.smallStrong),
      const SizedBox(height: 6),
      TextField(
        controller: controller, obscureText: obscure, keyboardType: keyboard, maxLines: maxLines, onChanged: onChanged,
        maxLength: maxLength, inputFormatters: formatters, enabled: enabled, textInputAction: textInputAction,
        style: context.t.body,
        decoration: InputDecoration(
          hintText: hint, hintStyle: context.t.body.copyWith(color: c.inkMuted), counterText: '', prefixText: prefix,
          prefixStyle: context.t.bodyStrong, isDense: false,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: maxLines > 1 ? 12 : 14),
          enabledBorder: b(c.borderStrong, 1.5), focusedBorder: b(c.focus, 2), disabledBorder: b(c.border, 1.5),
          filled: true, fillColor: c.surface,
        ),
      ),
    ]);
  }
}

class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.title, this.back = true, this.actions = const [], this.onBack});
  final String title;
  final bool back;
  final List<Widget> actions;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(children: [
        if (back) ...[
          Semantics(
            button: true, label: 'Kembali',
            child: InkWell(
              borderRadius: Rad.rMd,
              onTap: onBack ?? () => context.canPop() ? context.pop() : context.go('/beranda'),
              child: Container(
                width: 44, height: 44, alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: Rad.rMd, border: Border.all(color: c.borderStrong, width: 1.5)),
                child: Icon(Icons.chevron_left_rounded, color: c.ink, size: 26),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(child: Text(title, style: context.t.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ...actions,
      ]),
    );
  }
}

class IconBox extends StatelessWidget {
  const IconBox({super.key, required this.icon, this.size = 44, this.bg, this.fg, this.radius});
  final IconData icon;
  final double size;
  final Color? bg, fg;
  final double? radius;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: size, height: size, alignment: Alignment.center,
      decoration: BoxDecoration(color: bg ?? c.sand, borderRadius: BorderRadius.circular(radius ?? Rad.md)),
      child: Icon(icon, size: size * 0.5, color: fg ?? c.brown),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(), style: context.t.caption.copyWith(color: color));
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(Sp.s4), this.color, this.outlined = false});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;
  final bool outlined;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final deco = BoxDecoration(
      color: color ?? (outlined ? c.surface : c.surfaceRaised), borderRadius: Rad.rMd,
      border: outlined ? Border.all(color: c.borderStrong, width: 1.5) : null,
    );
    final inner = Container(padding: padding, decoration: deco, child: child);
    if (onTap == null) return inner;
    return Material(color: Colors.transparent, child: InkWell(borderRadius: Rad.rMd, onTap: onTap, child: inner));
  }
}

class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.options, required this.selected, required this.onSelect, this.padding = const EdgeInsets.symmetric(horizontal: 20)});
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal, padding: padding, itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final on = options[i] == selected;
          return Semantics(
            button: true, selected: on,
            child: InkWell(
              borderRadius: BorderRadius.circular(22), onTap: () => onSelect(options[i]),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16), alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? c.brand : c.surface, borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: on ? c.brand : c.borderStrong, width: 1.5),
                ),
                child: Text(options[i], style: context.t.smallStrong.copyWith(color: on ? c.onBrand : c.ink)),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off_rounded, size: 40, color: context.c.inkMuted),
            const SizedBox(height: 12),
            Text(message, style: context.t.body, textAlign: TextAlign.center),
            if (onRetry != null) ...[const SizedBox(height: 16), SizedBox(width: 180, child: OutlineButton2(label: 'Coba lagi', onPressed: onRetry, height: 44))],
          ]),
        ),
      );
}

class EmptyView extends StatelessWidget {
  const EmptyView(this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(children: [
          Icon(icon, size: 40, color: context.c.inkMuted),
          const SizedBox(height: 12),
          Text(text, style: context.t.body.copyWith(color: context.c.inkMuted), textAlign: TextAlign.center),
        ]),
      );
}

/// Memuat data async dengan status loading / galat / ulangi.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  late Future<T> _f;
  @override
  void initState() {
    super.initState();
    _f = widget.load();
  }

  Future<void> _reload() async {
    final f = widget.load();
    setState(() => _f = f);
    try {
      await f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _f,
        builder: (ctx, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return ErrorView(message: errMsg(snap.error!), onRetry: _reload);
          return widget.builder(ctx, snap.data as T, _reload);
        },
      );
}

/// Kerangka halaman dengan top bar.
class Screen extends StatelessWidget {
  const Screen({super.key, required this.title, required this.child, this.back = true, this.actions = const [], this.bottom, this.onBack});
  final String title;
  final Widget child;
  final bool back;
  final List<Widget> actions;
  final Widget? bottom;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            TopBar(title: title, back: back, actions: actions, onBack: onBack),
            Expanded(child: child),
            if (bottom != null) bottom!,
          ]),
        ),
      );
}

class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
        decoration: BoxDecoration(color: context.c.surface, border: Border(top: BorderSide(color: context.c.border))),
        child: child,
      );
}

/// Baris menu dengan ikon, judul, subjudul, dan panah.
class MenuTile extends StatelessWidget {
  const MenuTile({super.key, required this.icon, required this.title, this.subtitle, this.onTap, this.trailing});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: Rad.rMd, onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              IconBox(icon: icon),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: context.t.bodyStrong),
                if (subtitle != null) Text(subtitle!, style: context.t.small.copyWith(color: c.inkMuted)),
              ])),
              trailing ?? Icon(Icons.chevron_right_rounded, color: c.inkMuted),
            ]),
          ),
        ),
      ),
    );
  }
}

class Qty extends StatelessWidget {
  const Qty({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 99});
  final int value, min, max;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget btn(IconData i, String label, VoidCallback? f) => Semantics(
          button: true, label: label,
          child: InkWell(
            borderRadius: Rad.rMd, onTap: f,
            child: Container(
              width: 44, height: 44, alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: Rad.rMd, border: Border.all(color: f == null ? c.border : c.borderStrong, width: 1.5)),
              child: Icon(i, color: f == null ? c.inkMuted : c.ink),
            ),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(Icons.remove, 'Kurangi', value > min ? () => onChanged(value - 1) : null),
      SizedBox(width: 48, child: Center(child: Text('$value', style: context.t.title))),
      btn(Icons.add, 'Tambah', value < max ? () => onChanged(value + 1) : null),
    ]);
  }
}
