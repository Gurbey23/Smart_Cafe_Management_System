import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/theme.dart';

/// Ürün görseli: `imageUrl` varsa ağdan, yoksa kategoriye göre vektör çizim
/// (Penpot'taki fincan illüstrasyonu gibi).
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.imageUrl,
    required this.category,
    this.radius = 10,
  });

  final String? imageUrl;
  final String category;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = AppConfig.resolveUrl(imageUrl);
    final placeholder = CustomPaint(painter: _ProductPainter(_kind(category)));
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: ColoredBox(
        color: AppColors.caramelLight,
        child: url == null
            ? placeholder
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : placeholder,
              ),
      ),
    );
  }

  static _Kind _kind(String category) {
    final c = category.toLowerCase();
    if (c.contains('iced') || c.contains('cold')) return _Kind.glass;
    if (c.contains('coffee') || c.contains('tea')) return _Kind.cup;
    return _Kind.plate;
  }
}

enum _Kind { cup, glass, plate }

class _ProductPainter extends CustomPainter {
  _ProductPainter(this.kind);
  final _Kind kind;

  static const _saucer = Color(0xFFCBB7A3);
  static const _coffee = AppColors.caramel;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final fill = Paint()..style = PaintingStyle.fill;

    // Tabak/altlık
    canvas.drawOval(
      Rect.fromCenter(center: c.translate(0, s * 0.22), width: s * 0.78, height: s * 0.2),
      fill..color = _saucer,
    );

    switch (kind) {
      case _Kind.cup:
        final body = RRect.fromRectAndCorners(
          Rect.fromCenter(center: c.translate(0, s * 0.04), width: s * 0.46, height: s * 0.34),
          bottomLeft: Radius.circular(s * 0.08),
          bottomRight: Radius.circular(s * 0.08),
        );
        canvas.drawRRect(body, fill..color = AppColors.white);
        final rim = Rect.fromCenter(center: c.translate(0, -s * 0.13), width: s * 0.46, height: s * 0.14);
        canvas.drawOval(rim, fill..color = _coffee);
        canvas.drawOval(
          Rect.fromCenter(center: rim.center, width: rim.width * 0.58, height: rim.height * 0.5),
          fill..color = AppColors.caramelLight,
        );
      case _Kind.glass:
        final path = Path()
          ..moveTo(c.dx - s * 0.2, c.dy - s * 0.24)
          ..lineTo(c.dx + s * 0.2, c.dy - s * 0.24)
          ..lineTo(c.dx + s * 0.16, c.dy + s * 0.2)
          ..lineTo(c.dx - s * 0.16, c.dy + s * 0.2)
          ..close();
        canvas.drawPath(path, fill..color = AppColors.white);
        final drink = Path()
          ..moveTo(c.dx - s * 0.185, c.dy - s * 0.06)
          ..lineTo(c.dx + s * 0.185, c.dy - s * 0.06)
          ..lineTo(c.dx + s * 0.16, c.dy + s * 0.2)
          ..lineTo(c.dx - s * 0.16, c.dy + s * 0.2)
          ..close();
        canvas.drawPath(drink, fill..color = _coffee.withValues(alpha: 0.75));
        canvas.drawLine(
          c.translate(s * 0.06, -s * 0.36),
          c.translate(s * 0.02, -s * 0.06),
          Paint()
            ..color = AppColors.espresso
            ..strokeWidth = s * 0.03
            ..strokeCap = StrokeCap.round,
        );
      case _Kind.plate:
        final slice = Path()
          ..moveTo(c.dx - s * 0.22, c.dy + s * 0.16)
          ..lineTo(c.dx + s * 0.24, c.dy + s * 0.16)
          ..lineTo(c.dx + s * 0.18, c.dy - s * 0.12)
          ..close();
        canvas.drawPath(slice, fill..color = const Color(0xFFE9C98F));
        canvas.drawPath(
          Path()
            ..moveTo(c.dx + s * 0.18, c.dy - s * 0.12)
            ..lineTo(c.dx + s * 0.24, c.dy + s * 0.16)
            ..lineTo(c.dx + s * 0.27, c.dy + s * 0.13)
            ..lineTo(c.dx + s * 0.21, c.dy - s * 0.14)
            ..close(),
          fill..color = _coffee,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _ProductPainter old) => old.kind != kind;
}
