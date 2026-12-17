import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Menampilkan instruksi pembayaran dan menunggu status lunas.
/// Mengembalikan 'paid', 'pending' (sudah transfer manual) atau null (ditutup).
Future<String?> showPaymentSheet(BuildContext context, {required Json payment}) {
  return showModalBottomSheet<String>(
    context: context, isScrollControlled: true, isDismissible: true, useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) => _PaymentSheet(payment: payment, api: context.read<Api>()),
  );
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.payment, required this.api});
  final Json payment;
  final Api api;
  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  http.Client? _sseClient;
  StreamSubscription<String>? _sseSub;
  bool _mock = false, _busy = false;

  Json get _ins => Map<String, dynamic>.from(widget.payment['instructions'] as Map);
  String get _ref => widget.payment['ref'] as String;

  @override
  void initState() {
    super.initState();
    widget.api.get('/config').then((r) {
      if (mounted) setState(() => _mock = r['paymentMock'] == true);
    }).catchError((_) {});
    _listenPaid();
  }

  @override
  void dispose() {
    _sseSub?.cancel();
    _sseClient?.close();
    super.dispose();
  }

  Future<void> _listenPaid() async {
    try {
      final client = http.Client();
      _sseClient = client;
      final req = http.Request('GET', Uri.parse('${widget.api.baseUrl}/payments/$_ref/events'));
      if (widget.api.token != null) req.headers['Authorization'] = 'Bearer ${widget.api.token}';
      final resp = await client.send(req);
      if (resp.statusCode != 200) return;
      _sseSub = resp.stream.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
        if (line.startsWith('data:') && line.contains('"paid"') && mounted) {
          Navigator.of(context).pop('paid');
        }
      });
    } catch (_) {}
  }

  Future<void> _simulate() async {
    setState(() => _busy = true);
    try {
      await widget.api.post('/payments/$_ref/simulate');
      if (mounted) Navigator.of(context).pop('paid');
    } catch (e) {
      if (mounted) snack(context, errMsg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadQr(String qrData, int amount, String expiresAt) async {
    setState(() => _busy = true);
    try {
      final doc = pw.Document();
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a5,
        build: (_) => pw.Center(
          child: pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
            pw.Text('Masjid Saifillah', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF0F6A96))),
            pw.SizedBox(height: 4),
            pw.Text('Order ID: $_ref', style: const pw.TextStyle(fontSize: 12)),
            pw.SizedBox(height: 4),
            pw.Text(rupiah(amount), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 16),
            pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: qrData, width: 200, height: 200),
            pw.SizedBox(height: 14),
            pw.Text('Berlaku sampai ${tanggalJam(parseTime(expiresAt))}', style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
          ]),
        ),
      ));
      await Printing.sharePdf(bytes: await doc.save(), filename: 'qris-$_ref.pdf');
    } catch (e) {
      if (mounted) snack(context, 'Gagal mengunduh QR: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final type = _ins['type'];
    final amount = (widget.payment['amount'] as num).toInt();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 16),
        Text('Selesaikan pembayaran', style: context.t.title),
        const SizedBox(height: 4),
        Text(rupiah(amount), style: context.t.heading.copyWith(color: c.brand)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: Text('Order ID: $_ref', style: context.t.small.copyWith(color: c.inkMuted))),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: _ref));
              snack(context, 'Order ID disalin');
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.copy_rounded, size: 15, color: c.brand),
                const SizedBox(width: 4),
                Text('Salin', style: context.t.smallStrong.copyWith(color: c.brand)),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        if (type == 'qris') ...[
          Center(
            child: Container(
              padding: const EdgeInsets.all(12), color: Colors.white,
              child: QrImageView(data: '${_ins['qrString']}', size: 200, backgroundColor: Colors.white),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => _downloadQr('${_ins['qrString']}', amount, widget.payment['expiresAt'] as String),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Download QR Code'),
            ),
          ),
        ]
        else
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${_ins['bank']}', style: context.t.small.copyWith(color: c.inkMuted)),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(child: SelectableText('${_ins['number']}', style: context.t.heading)),
                IconButton(
                  tooltip: 'Salin nomor',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: '${_ins['number']}'));
                    snack(context, 'Nomor disalin');
                  },
                  icon: Icon(Icons.copy_rounded, color: c.brand),
                ),
              ]),
              if (_ins['holder'] != null) Text('a.n. ${_ins['holder']}', style: context.t.small),
            ]),
          ),
        const SizedBox(height: 12),
        Text('${_ins['note']}', style: context.t.small.copyWith(color: c.inkMuted), textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text('Berlaku sampai ${tanggalJam(parseTime(widget.payment['expiresAt'] as String))}', style: context.t.small.copyWith(color: c.inkMuted), textAlign: TextAlign.center),
        const SizedBox(height: 20),
        if (type == 'transfer')
          PrimaryButton(label: 'Saya sudah transfer', onPressed: () => Navigator.of(context).pop('pending'))
        else
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 12),
            Text('Menunggu pembayaran...', style: context.t.small.copyWith(color: c.inkMuted)),
          ]),
        if (_mock && type != 'transfer') ...[
          const SizedBox(height: 16),
          OutlineButton2(label: 'Simulasikan pembayaran berhasil (mode uji)', onPressed: _busy ? null : _simulate),
        ],
        const SizedBox(height: 8),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('Bayar nanti', style: context.t.smallStrong.copyWith(color: c.brand))),
      ]),
    );
  }
}
