import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'api.dart';
import 'format.dart';

pw.Widget _row(String k, String v, {bool bold = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text(k, style: const pw.TextStyle(color: PdfColors.grey700)),
        pw.Text(v, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
      ]),
    );

Future<void> shareReceipt(Json d, String donor) async {
  final doc = pw.Document();
  final paid = d['paidAt'] != null ? parseTime(d['paidAt'] as String) : DateTime.now();
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a5,
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Text('Masjid Saifillah', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF0F6A96))),
      pw.Text('Cluster Sevilla BSD'),
      pw.SizedBox(height: 16),
      pw.Text('KUITANSI INFAQ', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      pw.Divider(),
      _row('Nomor', '${d['ref'] ?? d['receiptNo']}'),
      _row('Tanggal', tanggalJam(paid)),
      _row('Donatur', d['anonymous'] == true ? 'Hamba Allah' : donor),
      _row('Keperluan', '${d['title']}'),
      _row('Metode', {'qris': 'QRIS', 'va': 'Virtual Account', 'tf': 'Transfer bank'}['${d['method']}'] ?? '${d['method']}'),
      pw.Divider(),
      _row('Jumlah', rupiah(d['amount'] as num), bold: true),
      pw.Spacer(),
      pw.Text('Jazakumullah khairan. Semoga menjadi amal jariyah.'),
    ]),
  ));
  await Printing.sharePdf(bytes: await doc.save(), filename: 'kuitansi-${d['ref'] ?? d['receiptNo']}.pdf');
}

Future<void> shareCashReport(Json r) async {
  final doc = pw.Document();
  final parts = '${r['month']}'.split('-');
  final title = '${bulanNama(int.parse(parts[1]))} ${parts[0]}';
  final entries = (r['entries'] as List).cast<Map>();
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    build: (_) => [
      pw.Text('Laporan Kas Masjid Saifillah', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
      pw.Text('Periode $title - ${r['managedBy']}'),
      pw.SizedBox(height: 12),
      _row('Saldo kas', rupiah(r['balance'] as num), bold: true),
      _row('Total masuk', rupiah(r['totalIn'] as num)),
      _row('Total keluar', rupiah(r['totalOut'] as num)),
      pw.SizedBox(height: 12),
      pw.TableHelper.fromTextArray(
        headers: ['Tanggal', 'Uraian', 'Keterangan', 'Jumlah'],
        data: [
          for (final e in entries)
            [tanggalPendek(parseTime('${e['at']}')), '${e['title']}', '${e['note']}', '${e['type'] == 'in' ? '+' : '-'} ${rupiah(e['amount'] as num)}'],
        ],
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        cellAlignments: {3: pw.Alignment.centerRight},
      ),
    ],
  ));
  await Printing.sharePdf(bytes: await doc.save(), filename: 'laporan-kas-${r['month']}.pdf');
}
