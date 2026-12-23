import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/services/photo_proof_service.dart';

/// Exception thrown when a `.zip` backup fails manifest, format, or path-safety validation.
class BackupValidationException implements Exception {
  final String message;

  const BackupValidationException(this.message);

  @override
  String toString() => 'BackupValidationException: $message';
}

/// Full `.zip` backup & restore service preserving all 11 Hive boxes and proof photos.
abstract final class BackupService {
  static const String manifestFileName = 'manifest.json';
  static const String boxesFileName = 'boxes.json';
  static const String photosPrefix = 'photos';
  static const String appId = 'smart_organizer';
  static const int backupVersion = 1;

  /// Creates a validated `.zip` backup inside [targetDirPath] containing `manifest.json`,
  /// `boxes.json`, and existing local photo assets under `photos/`.
  static Future<File> createBackupZip({
    required String targetDirPath,
    String? photosDirPath,
  }) async {
    final boxesPayload = LocalStore.exportAllBoxesMap();
    final now = DateTime.now();
    final stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final outDir = Directory(targetDirPath);
    if (!outDir.existsSync()) {
      await outDir.create(recursive: true);
    }
    final outPath = '${outDir.path}/smart_organizer_backup_$stamp.zip';
    final createdAtMs = now.millisecondsSinceEpoch;

    await Isolate.run(
      () => _packZipIsolate(
        boxesPayload: boxesPayload,
        outPath: outPath,
        photosDirPath: photosDirPath,
        createdAtMs: createdAtMs,
      ),
    );
    return File(outPath);
  }

  /// Exports a `.zip` backup to temporary storage and opens the system share sheet.
  static Future<File> exportAndShareZip() async {
    final tmpDir = await getTemporaryDirectory();
    final docsDir = await getApplicationDocumentsDirectory();
    final file = await createBackupZip(
      targetDirPath: tmpDir.path,
      photosDirPath: '${docsDir.path}/${PhotoProofService.rootFolderName}',
    );
    await Share.shareXFiles(
      <XFile>[XFile(file.path, mimeType: 'application/zip')],
      subject: 'Smart Organizer Backup',
      text: 'Smart Organizer Backup (.zip)',
    );
    return file;
  }

  /// Validates [zipFile] first (rejecting path traversal or missing manifest) before mutating Hive.
  static Future<void> restoreBackupZip(
    File zipFile, {
    String? photosTargetDirPath,
  }) async {
    if (!zipFile.existsSync()) {
      throw const BackupValidationException('Backup file does not exist.');
    }
    final bytes = await zipFile.readAsBytes();
    if (bytes.isEmpty) {
      throw const BackupValidationException('Backup file is empty.');
    }

    final targetPhotosBase =
        photosTargetDirPath ??
        '${(await getApplicationDocumentsDirectory()).path}/${PhotoProofService.rootFolderName}';

    final parsedBoxes = await Isolate.run(
      () => _validateAndUnpackZipIsolate(bytes, targetPhotosBase),
    );

    await LocalStore.importAllBoxesMap(parsedBoxes);
  }

  /// Opens a file picker for `.zip` backups and restores into [LocalStore] if confirmed.
  static Future<bool> pickAndRestoreBackup() async {
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: 'Select Smart Organizer Backup (.zip)',
      type: FileType.custom,
      allowedExtensions: const <String>['zip'],
    );
    if (picked == null || picked.files.isEmpty) return false;
    final path = picked.files.single.path;
    if (path == null || path.trim().isEmpty) return false;

    await restoreBackupZip(File(path));
    return true;
  }

  static void _packZipIsolate({
    required Map<String, dynamic> boxesPayload,
    required String outPath,
    required String? photosDirPath,
    required int createdAtMs,
  }) {
    final archive = Archive();
    final packedFiles = <String, String>{};
    var photoCount = 0;

    Object? transformNode(Object? node) => switch (node) {
      Map() => <String, dynamic>{
        for (final e in node.entries) '${e.key}': transformNode(e.value),
      },
      List() => <dynamic>[for (final item in node) transformNode(item)],
      String() => _packPhotoIfLocal(node, packedFiles, archive),
      _ => node,
    };

    final updatedBoxes = transformNode(boxesPayload) as Map<String, dynamic>;

    // Also include any unreferenced files in photosDirPath so backup is complete.
    if (photosDirPath != null && photosDirPath.trim().isNotEmpty) {
      final dir = Directory(photosDirPath);
      if (dir.existsSync()) {
        for (final entity in dir.listSync(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is File) {
            _packPhotoIfLocal(entity.path, packedFiles, archive);
          }
        }
      }
    }
    photoCount = packedFiles.length;

    final manifestMap = <String, dynamic>{
      'app': appId,
      'version': backupVersion,
      'createdAtMs': createdAtMs,
      'photoCount': photoCount,
      'boxes': LocalStore.allBoxNames,
    };

    final manifestBytes = utf8.encode(
      const JsonEncoder.withIndent('  ').convert(manifestMap),
    );
    archive.addFile(
      ArchiveFile(manifestFileName, manifestBytes.length, manifestBytes),
    );

    final boxesBytes = utf8.encode(jsonEncode(updatedBoxes));
    archive.addFile(ArchiveFile(boxesFileName, boxesBytes.length, boxesBytes));

    final zipBytes = ZipEncoder().encode(archive);
    File(outPath).writeAsBytesSync(zipBytes, flush: true);
  }

  static String _packPhotoIfLocal(
    String value,
    Map<String, String> packedFiles,
    Archive archive,
  ) {
    final looksLikePath =
        value.length > 3 &&
        !value.contains('\n') &&
        (value.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(value));
    if (!looksLikePath) return value;

    final file = File(value);
    if (!file.existsSync()) return value;

    final existing = packedFiles[value];
    if (existing != null) return existing;

    final normalized = value.replaceAll(r'\', '/');
    final segments = normalized.split('/');
    final folder = segments.length > 1
        ? _sanitizeSegment(segments[segments.length - 2])
        : 'media';
    final fileName = _sanitizeSegment(segments.last);
    var archivePath = '$photosPrefix/$folder/$fileName';
    var suffix = 2;
    while (packedFiles.values.contains(archivePath)) {
      archivePath = '$photosPrefix/$folder/${suffix}_$fileName';
      suffix++;
    }

    final fileBytes = file.readAsBytesSync();
    archive.addFile(ArchiveFile(archivePath, fileBytes.length, fileBytes));
    packedFiles[value] = archivePath;
    return archivePath;
  }

  static String _sanitizeSegment(String seg) {
    final cleaned = seg.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') return 'file';
    return cleaned;
  }

  static Map<String, dynamic> _validateAndUnpackZipIsolate(
    List<int> zipBytes,
    String targetPhotosBase,
  ) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (e) {
      throw BackupValidationException('Malformed ZIP archive: $e');
    }

    String? manifestRaw;
    String? boxesRaw;
    final photoEntries = <({String relPath, List<int> bytes})>[];

    // Phase 1: Validate every entry BEFORE writing any files to disk.
    for (final entry in archive) {
      final rawName = entry.name;
      if (rawName.contains(r'\') ||
          rawName.startsWith('/') ||
          RegExp(r'^[A-Za-z]:').hasMatch(rawName)) {
        throw BackupValidationException(
          'Unsafe archive path rejected: $rawName',
        );
      }

      final parts = rawName.split('/');
      for (var i = 0; i < parts.length; i++) {
        final seg = parts[i];
        final isTrailingDirEmpty = !entry.isFile && i == parts.length - 1;
        if (seg == '..' || seg == '.' || (seg.isEmpty && !isTrailingDirEmpty)) {
          throw BackupValidationException(
            'Unsafe path traversal segment rejected: $rawName',
          );
        }
      }

      if (!entry.isFile) continue;

      if (rawName == manifestFileName) {
        final content = entry.readBytes();
        if (content != null) {
          manifestRaw = utf8.decode(content, allowMalformed: false);
        }
        continue;
      }

      if (rawName == boxesFileName) {
        final content = entry.readBytes();
        if (content != null) {
          boxesRaw = utf8.decode(content, allowMalformed: false);
        }
        continue;
      }

      if (rawName.startsWith('$photosPrefix/')) {
        final bytes = entry.readBytes();
        if (bytes != null) {
          photoEntries.add((relPath: rawName, bytes: bytes));
        }
      }
    }

    if (manifestRaw == null) {
      throw const BackupValidationException('Missing manifest.json in backup.');
    }
    if (boxesRaw == null) {
      throw const BackupValidationException('Missing boxes.json in backup.');
    }

    final Object? manifestObj;
    final Object? boxesObj;
    try {
      manifestObj = jsonDecode(manifestRaw);
      boxesObj = jsonDecode(boxesRaw);
    } catch (e) {
      throw BackupValidationException('Invalid JSON inside backup: $e');
    }

    if (manifestObj is! Map) {
      throw const BackupValidationException('Invalid manifest.json format.');
    }
    if (manifestObj['app'] != appId) {
      throw const BackupValidationException(
        'Backup archive does not belong to Smart Organizer.',
      );
    }
    final version = manifestObj['version'];
    if (version is! int || version != backupVersion) {
      throw BackupValidationException('Unsupported backup version: $version');
    }
    if (boxesObj is! Map) {
      throw const BackupValidationException('Invalid boxes.json root object.');
    }

    // Validate box shape before extracting photos.
    final boxesMap = Map<String, dynamic>.from(boxesObj);
    for (final boxName in LocalStore.allBoxNames) {
      final rawBox = boxesMap[boxName];
      if (rawBox != null && rawBox is! Map) {
        throw BackupValidationException('Invalid box structure for $boxName.');
      }
    }

    // Phase 2: Extract validated photo files.
    final placedMap = <String, String>{};
    if (photoEntries.isNotEmpty) {
      final restoredRoot = Directory('$targetPhotosBase/restored');
      if (!restoredRoot.existsSync()) {
        restoredRoot.createSync(recursive: true);
      }
      for (final photo in photoEntries) {
        final relSub = photo.relPath.substring(photosPrefix.length + 1);
        final outFile = File('${restoredRoot.path}/$relSub');
        outFile.parent.createSync(recursive: true);
        outFile.writeAsBytesSync(photo.bytes, flush: true);
        placedMap[photo.relPath] = outFile.path;
      }
    }

    Object? restorePaths(Object? node) => switch (node) {
      Map() => <String, dynamic>{
        for (final e in node.entries) '${e.key}': restorePaths(e.value),
      },
      List() => <dynamic>[for (final item in node) restorePaths(item)],
      String() => placedMap[node] ?? node,
      _ => node,
    };

    return Map<String, dynamic>.from(restorePaths(boxesMap) as Map);
  }
}
