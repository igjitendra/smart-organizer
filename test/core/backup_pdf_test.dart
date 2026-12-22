import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/services/backup_service.dart';
import 'package:smart_organizer/services/pdf_report_service.dart';
import 'package:smart_organizer/services/photo_proof_service.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('so_svc_test_');
    await LocalStore.init(testDir: tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  test('BackupService rejects path traversal & missing manifest without clearing live store, and roundtrips valid zip', () async {
    await LocalStore.writeStore(
      const GodownStore(storeId: 's1', name: 'SafeStore', code: 'SAFE'),
    );

    final traversalArchive = Archive()
      ..addFile(
        ArchiveFile.string(
          'manifest.json',
          '{"app":"smart_organizer","version":1}',
        ),
      )
      ..addFile(ArchiveFile.string('boxes.json', '{}'))
      ..addFile(ArchiveFile.string('../escape.txt', 'bad'));
    final badZip = File('${tempDir.path}/bad_traversal.zip')
      ..writeAsBytesSync(ZipEncoder().encode(traversalArchive));

    await expectLater(
      () => BackupService.restoreBackupZip(
        badZip,
        photosTargetDirPath: '${tempDir.path}/photos',
      ),
      throwsA(isA<BackupValidationException>()),
    );
    expect(LocalStore.readStores().single.name, 'SafeStore');

    final noManifestArchive = Archive()
      ..addFile(ArchiveFile.string('boxes.json', '{}'));
    final noManifestZip = File('${tempDir.path}/no_manifest.zip')
      ..writeAsBytesSync(ZipEncoder().encode(noManifestArchive));
    await expectLater(
      () => BackupService.restoreBackupZip(
        noManifestZip,
        photosTargetDirPath: '${tempDir.path}/photos',
      ),
      throwsA(isA<BackupValidationException>()),
    );
    expect(LocalStore.readStores().single.name, 'SafeStore');

    final goodZip = await BackupService.createBackupZip(
      targetDirPath: tempDir.path,
      photosDirPath: '${tempDir.path}/photos',
    );
    await LocalStore.clearAllForTest();
    expect(LocalStore.readStores(), isEmpty);

    await BackupService.restoreBackupZip(
      goodZip,
      photosTargetDirPath: '${tempDir.path}/photos',
    );
    expect(LocalStore.readStores().single.name, 'SafeStore');
  });

  test('PdfReportService generates ASCII-safe stock, challan, and QR sticker sheet PDFs, and PhotoProofService strips bullet', () async {
    final stamp = PhotoProofService.buildAsciiStamp(
      DateTime(2026, 12, 22, 14, 5),
      'पाइप Rack A • Bin 1',
    );
    expect(stamp.contains('\u2022'), isFalse);
    expect(stamp.startsWith('22 Dec 2026 - 02:05 PM'), isTrue);

    final stockPdf = await PdfReportService.generateStockReportPdf(
      outDirPath: tempDir.path,
      storeName: 'Main Godown (मेन)',
      items: const <MaterialItem>[
        MaterialItem(
          itemId: 'i1',
          storeId: 's1',
          name: 'GI Pipe',
          categoryId: 'pipes',
        ),
      ],
      variants: const <SizeVariant>[
        SizeVariant(
          variantId: 'v1',
          itemId: 'i1',
          storeId: 's1',
          binId: 'b1',
          label: '1/2"',
          quantity: 10,
          unit: StockUnit.pcs,
          unitRate: 250,
        ),
      ],
      bins: const <StorageBin>[
        StorageBin(
          binId: 'b1',
          storeId: 's1',
          rackId: 'r1',
          shelfLabel: 'S1',
          binCode: 'RA-S1',
        ),
      ],
    );
    expect(stockPdf.existsSync(), isTrue);
    expect(stockPdf.lengthSync(), greaterThan(500));

    final challanPdf = await PdfReportService.generateChallanPdf(
      outDirPath: tempDir.path,
      storeName: 'Main Godown',
      movements: const <StockMovement>[
        StockMovement(
          movementId: 'm1',
          storeId: 's1',
          itemId: 'i1',
          variantId: 'v1',
          type: MovementType.outIssue,
          quantity: 2,
          signedDelta: -2,
          balanceBefore: 10,
          balanceAfter: 8,
          partyNameSnapshot: 'Ramesh',
          ratePerUnit: 250,
          totalAmount: 500,
          dateKey: '2026-12-22',
          createdAtMs: 1000,
        ),
      ],
    );
    expect(challanPdf.existsSync(), isTrue);
    expect(challanPdf.lengthSync(), greaterThan(500));

    final qrPdf = await PdfReportService.generateQrStickersPdf(
      outDirPath: tempDir.path,
      storeName: 'Main Godown',
      bins: const <StorageBin>[
        StorageBin(
          binId: 'b1',
          storeId: 's1',
          rackId: 'r1',
          shelfLabel: 'S1',
          binCode: 'RA-S1',
        ),
      ],
    );
    expect(qrPdf.existsSync(), isTrue);
    expect(qrPdf.lengthSync(), greaterThan(500));
  });
}
