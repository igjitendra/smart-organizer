import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';

/// Full-screen pinch-to-zoom photo proof viewer with optional deletion trigger.
class PhotoViewerPage extends StatelessWidget {
  const PhotoViewerPage({
    super.key,
    required this.filePath,
    required this.title,
    this.heroTag,
    this.onDelete,
  });

  final String filePath;
  final String title;
  final Object? heroTag;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final file = File(filePath);
    final imageWidget = file.existsSync()
        ? InteractiveViewer(
            minScale: 0.8,
            maxScale: 4.5,
            child: Image.file(file, fit: BoxFit.contain),
          )
        : const Icon(LucideIcons.imageOff, color: Colors.white54, size: 54);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        systemOverlayStyle: AppTheme.systemBars(Brightness.dark),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (onDelete != null)
            IconButton(
              onPressed: () {
                onDelete!();
                Navigator.of(context).pop();
              },
              icon: const Icon(LucideIcons.trash2, color: Colors.redAccent),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: heroTag != null
              ? Hero(tag: heroTag!, child: imageWidget)
              : imageWidget,
        ),
      ),
    );
  }
}
