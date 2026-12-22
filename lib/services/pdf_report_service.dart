import 'dart:io';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';

/// Generates ASCII-safe Stock Valuation, Movement Challan, and QR Sticker A4 PDFs.
abstract final class PdfReportService {
  /// Strips non-ASCII characters (`package:pdf` built-in fonts support ASCII only).
  static String asciiSafe(String raw, {String fallback = '-'}) {
    final normalized = raw
        .replaceAll('\u2022', '-')
        .replaceAll('\u20B9', 'Rs.')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '')
        .trim();
    return normalized.isEmpty ? fallback : normalized;
  }

  /// Generates an A4 Stock Valuation & Location report PDF inside [outDirPath].
  static Future<File> generateStockReportPdf({
    required String outDirPath,
    required String storeName,
    required List<MaterialItem> items,
    required List<SizeVariant> variants,
    required List<StorageBin> bins,
    Map<String, StorageRack> racksById = const <String, StorageRack>{},
    Map<String, MaterialCategory> categoriesById =
        const <String, MaterialCategory>{},
    bool includePricing = true,
  }) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    final itemsById = <String, MaterialItem>{
      for (final item in items) item.itemId: item,
    };
    final binsById = <String, StorageBin>{
      for (final bin in bins) bin.binId: bin,
    };

    var totalQty = 0.0;
    var totalValue = 0.0;
    var lowCount = 0;
    for (final v in variants) {
      totalQty += v.quantity;
      totalValue += v.quantity * v.unitRate;
      if (v.isLowStock || v.isOutOfStock) lowCount++;
    }

    final sortedVariants = List<SizeVariant>.from(variants)
      ..sort((a, b) {
        final nameA = itemsById[a.itemId]?.name ?? '';
        final nameB = itemsById[b.itemId]?.name ?? '';
        final byItem = nameA.toLowerCase().compareTo(nameB.toLowerCase());
        return byItem != 0 ? byItem : a.label.compareTo(b.label);
      });

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _pdfHeader(
          title: 'SMART ORGANIZER - STOCK REPORT',
          subtitle: asciiSafe(storeName, fallback: 'All Locations'),
          dateLine: asciiSafe(AppDateUtils.formatTimestampBanner(now)),
        ),
        footer: (context) => _pdfFooter(context),
        build: (context) => <pw.Widget>[
          _summaryBanner(<({String label, String value})>[
            (label: 'Items', value: '${items.length}'),
            (label: 'Variants', value: '${variants.length}'),
            (label: 'Total Qty', value: AppFormatters.formatNumber(totalQty)),
            (label: 'Low/Out', value: '$lowCount'),
            if (includePricing)
              (
                label: 'Valuation',
                value: AppFormatters.formatAsciiInr(totalValue),
              ),
          ]),
          pw.SizedBox(height: 14),
          if (sortedVariants.isEmpty)
            pw.Text(
              'No stock variants found in selected scope.',
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.green800,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              headers: <String>[
                'Item / Category',
                'Size / Spec',
                'Location',
                'Qty',
                if (includePricing) 'Rate',
                if (includePricing) 'Value',
              ],
              data: <List<String>>[
                for (final v in sortedVariants)
                  () {
                    final item = itemsById[v.itemId];
                    final cat = item != null
                        ? categoriesById[item.categoryId]
                        : null;
                    final bin = binsById[v.binId];
                    final rack = bin != null ? racksById[bin.rackId] : null;
                    final locText = bin == null
                        ? 'Unassigned'
                        : '${rack != null ? '${rack.code}/' : ''}${bin.binCode}';
                    final spec = <String>[
                      if (v.label.trim().isNotEmpty) v.label.trim(),
                      if (v.formattedDimensions.isNotEmpty)
                        v.formattedDimensions,
                    ].join(' • ');
                    final statusFlag = v.isOutOfStock
                        ? ' [OUT]'
                        : (v.isLowStock ? ' [LOW]' : '');
                    return <String>[
                      asciiSafe(
                        '${item?.name ?? 'Item'}${cat != null ? ' (${cat.nameEn})' : ''}',
                      ),
                      asciiSafe(spec.isEmpty ? 'Standard' : spec),
                      asciiSafe(locText),
                      asciiSafe(
                        '${AppFormatters.formatQty(v.quantity, v.unitDisplayLabel)}$statusFlag',
                      ),
                      if (includePricing)
                        AppFormatters.formatAsciiInr(v.unitRate),
                      if (includePricing)
                        AppFormatters.formatAsciiInr(v.quantity * v.unitRate),
                    ];
                  }(),
              ],
            ),
        ],
      ),
    );

    final dir = Directory(outDirPath);
    if (!dir.existsSync()) await dir.create(recursive: true);
    final file = File(
      '${dir.path}/smart_organizer_stock_${now.millisecondsSinceEpoch}.pdf',
    );
    await file.writeAsBytes(await pdf.save(), flush: true);
    return file;
  }

  /// Generates an A4 Movement / Issue Challan PDF inside [outDirPath].
  static Future<File> generateChallanPdf({
    required String outDirPath,
    required String storeName,
    required List<StockMovement> movements,
    Map<String, MaterialItem> itemsById = const <String, MaterialItem>{},
    Map<String, SizeVariant> variantsById = const <String, SizeVariant>{},
    String? partyFilterLabel,
    bool includePricing = true,
  }) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    final sorted = List<StockMovement>.from(movements)
      ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));

    var totalAmount = 0.0;
    for (final m in sorted) {
      totalAmount += m.totalAmount;
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _pdfHeader(
          title: 'SMART ORGANIZER - MOVEMENT CHALLAN',
          subtitle: asciiSafe(
            partyFilterLabel == null || partyFilterLabel.trim().isEmpty
                ? storeName
                : '$storeName | Party: $partyFilterLabel',
          ),
          dateLine: asciiSafe(AppDateUtils.formatTimestampBanner(now)),
        ),
        footer: (context) => _pdfFooter(context),
        build: (context) => <pw.Widget>[
          _summaryBanner(<({String label, String value})>[
            (label: 'Entries', value: '${sorted.length}'),
            if (includePricing)
              (
                label: 'Total Amount',
                value: AppFormatters.formatAsciiInr(totalAmount),
              ),
          ]),
          pw.SizedBox(height: 14),
          if (sorted.isEmpty)
            pw.Text(
              'No stock movements recorded for this selection.',
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.green800,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              headers: <String>[
                'Date',
                'Type',
                'Item & Size',
                'Qty',
                'Party / Ref',
                if (includePricing) 'Amount',
              ],
              data: <List<String>>[
                for (final m in sorted)
                  <String>[
                    asciiSafe(m.dateKey),
                    asciiSafe(m.type.name.toUpperCase()),
                    asciiSafe(
                      '${itemsById[m.itemId]?.name ?? m.itemId}'
                      '${variantsById[m.variantId]?.label.isNotEmpty == true ? ' (${variantsById[m.variantId]!.label})' : ''}',
                    ),
                    asciiSafe(
                      '${m.signedDelta >= 0 ? '+' : '-'}${AppFormatters.formatNumber(m.quantity)} ${variantsById[m.variantId]?.unitDisplayLabel ?? ''}',
                    ),
                    asciiSafe(
                      <String>[
                        if (m.partyNameSnapshot.isNotEmpty) m.partyNameSnapshot,
                        if (m.referenceNo.isNotEmpty) 'Ref:${m.referenceNo}',
                        if (m.note.isNotEmpty) m.note,
                      ].join(' | '),
                    ),
                    if (includePricing)
                      AppFormatters.formatAsciiInr(m.totalAmount),
                  ],
              ],
            ),
        ],
      ),
    );

    final dir = Directory(outDirPath);
    if (!dir.existsSync()) await dir.create(recursive: true);
    final file = File(
      '${dir.path}/smart_organizer_challan_${now.millisecondsSinceEpoch}.pdf',
    );
    await file.writeAsBytes(await pdf.save(), flush: true);
    return file;
  }

  /// Generates an A4 printable QR Bin Sticker sheet PDF for [bins].
  static Future<File> generateQrStickersPdf({
    required String outDirPath,
    required String storeName,
    required List<StorageBin> bins,
    Map<String, StorageRack> racksById = const <String, StorageRack>{},
  }) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    final safeStore = asciiSafe(storeName, fallback: 'Smart Organizer');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        header: (context) => _pdfHeader(
          title: 'SMART ORGANIZER - QR BIN STICKERS',
          subtitle: safeStore,
          dateLine: asciiSafe(AppDateUtils.formatTimestampBanner(now)),
        ),
        footer: (context) => _pdfFooter(context),
        build: (context) => <pw.Widget>[
          if (bins.isEmpty)
            pw.Text(
              'No shelf/bins available to generate QR stickers.',
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            )
          else
            pw.Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <pw.Widget>[
                for (final bin in bins)
                  () {
                    final rack = racksById[bin.rackId];
                    final rackLabel = rack == null
                        ? ''
                        : asciiSafe('${rack.name} (${rack.code})');
                    return pw.Container(
                      width: 265,
                      padding: const pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(
                          color: PdfColors.grey500,
                          width: 0.9,
                        ),
                        borderRadius: const pw.BorderRadius.all(
                          pw.Radius.circular(8),
                        ),
                      ),
                      child: pw.Row(
                        children: <pw.Widget>[
                          pw.BarcodeWidget(
                            barcode: pw.Barcode.qrCode(),
                            data: bin.qrPayload,
                            width: 74,
                            height: 74,
                          ),
                          pw.SizedBox(width: 10),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: <pw.Widget>[
                                pw.Text(
                                  asciiSafe(bin.binCode),
                                  style: pw.TextStyle(
                                    fontSize: 13,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  asciiSafe(bin.shelfLabel),
                                  style: const pw.TextStyle(
                                    fontSize: 9.5,
                                    color: PdfColors.grey800,
                                  ),
                                ),
                                if (rackLabel.isNotEmpty)
                                  pw.Text(
                                    rackLabel,
                                    style: const pw.TextStyle(
                                      fontSize: 8.5,
                                      color: PdfColors.grey700,
                                    ),
                                  ),
                                pw.SizedBox(height: 4),
                                pw.Text(
                                  safeStore,
                                  style: pw.TextStyle(
                                    fontSize: 8,
                                    fontWeight: pw.FontWeight.bold,
                                    color: PdfColors.green800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }(),
              ],
            ),
        ],
      ),
    );

    final dir = Directory(outDirPath);
    if (!dir.existsSync()) await dir.create(recursive: true);
    final file = File(
      '${dir.path}/smart_organizer_qr_stickers_${now.millisecondsSinceEpoch}.pdf',
    );
    await file.writeAsBytes(await pdf.save(), flush: true);
    return file;
  }

  /// Shares [pdfFile] via the Android share sheet.
  static Future<void> sharePdf(File pdfFile, {required String title}) async {
    await Share.shareXFiles(
      <XFile>[XFile(pdfFile.path, mimeType: 'application/pdf')],
      subject: title,
      text: title,
    );
  }

  static pw.Widget _pdfHeader({
    required String title,
    required String subtitle,
    required String dateLine,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 13.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.green800,
              ),
            ),
            pw.Text(
              dateLine,
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey700,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          subtitle,
          style: pw.TextStyle(
            fontSize: 10.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey800,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Divider(color: PdfColors.grey300, thickness: 0.7),
        pw.SizedBox(height: 6),
      ],
    );
  }

  static pw.Widget _pdfFooter(pw.Context context) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: <pw.Widget>[
        pw.Text(
          'Smart Organizer (Offline Inventory)',
          style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
        ),
        pw.Text(
          'Page ${context.pageNumber} of ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
        ),
      ],
    );
  }

  static pw.Widget _summaryBanner(List<({String label, String value})> stats) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        children: <pw.Widget>[
          for (final stat in stats)
            pw.Column(
              children: <pw.Widget>[
                pw.Text(
                  stat.value,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey900,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  stat.label,
                  style: const pw.TextStyle(
                    fontSize: 8.5,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
