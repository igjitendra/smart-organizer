import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';

/// Captures, resizes, compresses, and ASCII-timestamp-stamps item/rack/movement proof photos.
abstract final class PhotoProofService {
  static const String rootFolderName = 'smart_organizer_photos';
  static final ImagePicker _picker = ImagePicker();

  /// Captures or picks a photo, resizes <= 1080px, adds a dark ASCII timestamp bar, and saves to disk.
  static Future<String?> captureAndStamp({
    required ImageSource source,
    String folderName = 'proofs',
    String? tag,
  }) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 92,
      maxWidth: 1600,
    );
    if (picked == null) return null;

    final now = DateTime.now();
    final docsDir = await getApplicationDocumentsDirectory();
    final monthFolder = AppDateUtils.monthKey(now);
    final safeFolder = folderName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final outDir = Directory(
      '${docsDir.path}/$rootFolderName/$safeFolder/$monthFolder',
    );
    if (!outDir.existsSync()) {
      await outDir.create(recursive: true);
    }

    final prefix = safeFolder == 'bins' ? 'bin' : 'proof';
    final fileName = '${prefix}_${now.millisecondsSinceEpoch}.jpg';
    final outPath = '${outDir.path}/$fileName';
    final rawBytes = await File(picked.path).readAsBytes();
    final stampLine = buildAsciiStamp(now, tag);

    final encoded = await Isolate.run(
      () => _processImageBytes(rawBytes, stampLine),
    );
    if (encoded == null) return null;

    await File(outPath).writeAsBytes(encoded, flush: true);

    try {
      if (picked.path != outPath) {
        final tmp = File(picked.path);
        if (tmp.existsSync() && tmp.path.contains('cache')) {
          await tmp.delete();
        }
      }
    } catch (e) {
      debugPrint('PhotoProofService temp cleanup skipped: $e');
    }

    return outPath;
  }

  /// Builds an ASCII-safe stamp line (`dd MMM yyyy - hh:mm a | <tag>`).
  static String buildAsciiStamp(DateTime now, String? tag) {
    final ts = AppDateUtils.formatTimestampBanner(now)
        .replaceAll('\u2022', '-');
    final cleanTs = ts.replaceAll(RegExp(r'[^\x20-\x7E]'), '').trim();
    final cleanTag = (tag ?? '').replaceAll(RegExp(r'[^\x20-\x7E]'), '').trim();
    if (cleanTag.isEmpty) return '$cleanTs | Smart Organizer';
    final clipped = cleanTag.length > 26
        ? '${cleanTag.substring(0, 26)}...'
        : cleanTag;
    return '$cleanTs | $clipped';
  }

  static List<int>? _processImageBytes(List<int> bytes, String stampText) {
    final decoded = img.decodeImage(
      bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
    );
    if (decoded == null) return null;

    var working = img.bakeOrientation(decoded);
    if (working.width > 1080) {
      working = img.copyResize(working, width: 1080);
    } else if (working.height > 1080) {
      working = img.copyResize(working, height: 1080);
    }

    final barHeight = working.width >= 700 ? 48 : 34;
    final y1 = (working.height - barHeight).clamp(0, working.height);

    img.fillRect(
      working,
      x1: 0,
      y1: y1,
      x2: working.width,
      y2: working.height,
      color: img.ColorUint8.rgba(12, 12, 14, 215),
    );

    final font = working.width >= 680 ? img.arial24 : img.arial14;
    final textY = y1 + ((barHeight - (working.width >= 680 ? 24 : 14)) ~/ 2);

    img.drawString(
      working,
      stampText,
      font: font,
      x: 16,
      y: textY,
      color: img.ColorUint8.rgb(255, 255, 255),
    );

    return img.encodeJpg(working, quality: 78);
  }

  /// Deletes a single local photo file if it exists on disk.
  static Future<void> deletePhotoIfExists(String path) async {
    try {
      final file = File(path);
      if (file.existsSync()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('PhotoProofService delete failed ($path): $e');
    }
  }

  /// Deletes files inside `smart_organizer_photos` no longer referenced by [activePaths].
  static Future<int> deleteOrphanedPhotos(
    Set<String> activePaths, {
    String? rootDirPath,
  }) async {
    try {
      final base =
          rootDirPath ??
          '${(await getApplicationDocumentsDirectory()).path}/$rootFolderName';
      final rootDir = Directory(base);
      if (!rootDir.existsSync()) return 0;

      var removed = 0;
      await for (final entity in rootDir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        if (!activePaths.contains(entity.path)) {
          try {
            await entity.delete();
            removed++;
          } catch (_) {
            // Skip locked files gracefully.
          }
        }
      }
      return removed;
    } catch (e) {
      debugPrint('PhotoProofService orphan cleanup skipped: $e');
      return 0;
    }
  }
}
