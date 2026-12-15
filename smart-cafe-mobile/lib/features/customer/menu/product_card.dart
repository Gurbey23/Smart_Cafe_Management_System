import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/menu.dart';
import '../../../widgets/product_image.dart';

/// "180 kcal · Milk, Gluten" ya da "5 kcal · No listed allergens"
String itemMeta(MenuItem m) {
  final allergens = m.allergens.map((a) => allergenLabel(a.badgeCode, a.name)).join(', ');
  return '${m.calories} kcal · ${allergens.isEmpty ? 'No listed allergens' : allergens}';
}

/// Menü listesindeki ürün kartı (Penpot 05-digital-menu).
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.item, required this.onOpen});

  final MenuItem item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final soldOut = item.soldOut;
    return Opacity(
      opacity: soldOut ? 0.6 : 1,
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.sand),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: soldOut ? null : onOpen,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 104,
                  height: 116,
                  child: ProductImage(imageUrl: item.imageUrl, category: item.category),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(itemMeta(item),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.stone, fontSize: 12)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(formatPrice(item.price),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                          const SizedBox(width: 8),
                          if (soldOut)
                            const _Tag('Sold out', AppColors.occupiedBg, AppColors.occupiedFg)
                          else if (item.lowStock)
                            const _Tag('Few left', AppColors.amberBg, AppColors.amberFg),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 36,
                        child: FilledButton(
                          onPressed: soldOut ? null : onOpen,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          child: Text(soldOut ? 'Unavailable' : 'View details  +'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.bg, this.fg);
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text,
            style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
      );
}
