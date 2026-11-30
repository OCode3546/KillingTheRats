import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/history_models.dart';
import '../models/scan_models.dart';

/// Scan history exports (Phase 10): CSV for spreadsheets, PDF to keep or print.
abstract final class HistoryReport {
  static const csvHeader = [
    'scan_id',
    'type',
    'status',
    'started_utc',
    'finished_utc',
    'files_scanned',
    'bytes_scanned',
    'threats_found',
    'errors',
    'signature_version',
    'targets',
    'detection_path',
    'threat_name',
    'source',
    'severity',
    'action',
    'sha256',
    'detected_utc',
  ];

  /// One row per finding (scans without findings get one row with the
  /// finding columns empty). UTF-8 with a header row.
  static String csv(List<(ScanRecord, List<DetectionRecord>)> rows) {
    final out = StringBuffer()..writeln(csvHeader.map(_cell).join(','));
    for (final (s, detections) in rows) {
      final scanCells = [
        '${s.id}',
        s.type.name,
        s.status.name,
        _iso(s.startedAt),
        s.finishedAt == null ? '' : _iso(s.finishedAt!),
        '${s.counters.filesScanned}',
        '${s.counters.bytesScanned}',
        '${s.counters.threatsFound}',
        '${s.counters.errors}',
        s.dbVersion ?? '',
        s.targets.join('; '),
      ];
      if (detections.isEmpty) {
        out.writeln([...scanCells, '', '', '', '', '', '', ''].map(_cell).join(','));
      }
      for (final d in detections) {
        out.writeln(
          [
            ...scanCells,
            d.path,
            d.threatName,
            d.source,
            d.severity,
            d.action.name,
            d.sha256 ?? '',
            _iso(d.detectedAt),
          ].map(_cell).join(','),
        );
      }
    }
    return out.toString();
  }

  static String _iso(DateTime t) => t.toUtc().toIso8601String();

  /// RFC 4180 quoting, and a leading ' for values a spreadsheet would run
  /// as a formula (file names are attacker-controlled).
  static String _cell(String v) {
    var s = v;
    if (s.isNotEmpty && '=+-@\t\r'.contains(s[0])) s = "'$s";
    if (s.contains(RegExp(r'[",\n\r]'))) s = '"${s.replaceAll('"', '""')}"';
    return s;
  }

  /// A printable summary: totals, every scan, every finding.
  static Future<Uint8List> pdf(
    List<(ScanRecord, List<DetectionRecord>)> rows, {
    required DateTime generated,
    String appVersion = '',
  }) async {
    final doc = pw.Document(title: 'KillingTheRats scan history', creator: 'KillingTheRats $appVersion');
    final scans = rows.map((r) => r.$1).toList();
    final findings = [for (final (s, ds) in rows) ...ds.map((d) => (s, d))];
    final files = scans.fold<int>(0, (a, s) => a + s.counters.filesScanned);
    String date(DateTime t) {
      final l = t.toLocal();
      String two(int v) => v.toString().padLeft(2, '0');
      return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
    }

    final small = const pw.TextStyle(fontSize: 8);
    final header = pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => pw.Text(
          'KillingTheRats · scan history · ${date(generated)}',
          style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: small),
        ),
        build: (ctx) => [
          pw.Header(level: 0, text: 'Scan history'),
          pw.Text(
            '${scans.length} scans · $files files scanned · ${findings.length} findings '
            '(${findings.where((f) => f.$2.action == DetectionAction.quarantined).length} quarantined, '
            '${findings.where((f) => f.$2.action == DetectionAction.deleted).length} deleted)',
          ),
          pw.SizedBox(height: 12),
          pw.Header(level: 1, text: 'Scans'),
          pw.TableHelper.fromTextArray(
            headerStyle: header,
            cellStyle: small,
            headers: ['Started', 'Type', 'Status', 'Files', 'Threats', 'Errors', 'Signatures'],
            data: [
              for (final s in scans)
                [
                  date(s.startedAt),
                  s.type.label,
                  s.status.name,
                  '${s.counters.filesScanned}',
                  '${s.counters.threatsFound}',
                  '${s.counters.errors}',
                  s.dbVersion ?? '',
                ],
            ],
          ),
          if (findings.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Header(level: 1, text: 'Findings'),
            pw.TableHelper.fromTextArray(
              headerStyle: header,
              cellStyle: small,
              columnWidths: {0: const pw.FixedColumnWidth(70), 1: const pw.FlexColumnWidth(3)},
              headers: ['Detected', 'File', 'Detection', 'Kind', 'Action'],
              data: [
                for (final (_, d) in findings) [date(d.detectedAt), d.path, d.threatName, d.severity, d.action.name],
              ],
            ),
          ],
        ],
      ),
    );
    return doc.save();
  }

  static String suggestedName(DateTime now, String ext) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'killingtherats-history-${now.year}${two(now.month)}${two(now.day)}.$ext';
  }

  /// For tests: the counts a report is based on.
  static ScanCounters totals(List<ScanRecord> scans) => ScanCounters(
    filesScanned: scans.fold(0, (a, s) => a + s.counters.filesScanned),
    threatsFound: scans.fold(0, (a, s) => a + s.counters.threatsFound),
  );
}
