import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Captures branded share cards via [RepaintBoundary] and shares text/PNGs via WhatsApp or OS sheets.
abstract final class ShareCardService {
  /// Renders [boundaryKey] into a PNG file and shares it using `share_plus`.
  static Future<File?> captureAndShareWidget(
    GlobalKey boundaryKey, {
    required String fileNamePrefix,
    String? text,
    String? subject,
  }) async {
    final context = boundaryKey.currentContext;
    if (context == null) return null;

    final boundary = context.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final image = await boundary.toImage(pixelRatio: 2.5);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final tmpDir = await getTemporaryDirectory();
    final safePrefix = fileNamePrefix.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );
    final file = File(
      '${tmpDir.path}/${safePrefix}_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

    await Share.shareXFiles(
      <XFile>[XFile(file.path, mimeType: 'image/png')],
      text: text,
      subject: subject,
    );
    return file;
  }

  /// Shares plain-text summaries (e.g. Khata / Reorder WhatsApp text).
  static Future<void> shareText(String text, {String? subject}) async {
    await Share.share(text, subject: subject);
  }
}
