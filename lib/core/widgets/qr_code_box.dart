import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// Vector QR code display card rendered via `package:qr` and `CustomPainter`.
class QrCodeBox extends StatelessWidget {
  const QrCodeBox({
    super.key,
    required this.data,
    this.size = 210,
    this.foreground = const Color(0xFF111827),
    this.background = Colors.white,
  });

  final String data;
  final double size;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    QrImage? qrImage;
    try {
      final code = QrCode.fromData(
        data: data,
        errorCorrectLevel: QrErrorCorrectLevel.L,
      );
      qrImage = QrImage(code);
    } catch (_) {
      qrImage = null;
    }

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: qrImage == null
          ? Center(
              child: Icon(Icons.qr_code_2_rounded, size: 64, color: foreground),
            )
          : CustomPaint(
              painter: _QrPainter(qrImage: qrImage, foreground: foreground),
            ),
    );
  }
}

class _QrPainter extends CustomPainter {
  const _QrPainter({required this.qrImage, required this.foreground});

  final QrImage qrImage;
  final Color foreground;

  @override
  void paint(Canvas canvas, Size size) {
    final count = qrImage.moduleCount;
    if (count <= 0) return;
    final cell = size.width / count;
    final paint = Paint()
      ..color = foreground
      ..style = PaintingStyle.fill;

    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (qrImage.isDark(row, col)) {
          canvas.drawRect(
            Rect.fromLTWH(col * cell, row * cell, cell + 0.15, cell + 0.15),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) =>
      oldDelegate.qrImage != qrImage || oldDelegate.foreground != foreground;
}
