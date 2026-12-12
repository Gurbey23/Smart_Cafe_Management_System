import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../state/cart.dart';
import '../../../state/customer_tabs.dart';
import '../../../state/table_session.dart';
import '../../../widgets/product_image.dart';
import '../menu/product_detail_screen.dart';

/// Sepet (Penpot 04-cart-checkout/01-shopping-cart ve empty-cart).
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<Cart>();
    final table = context.watch<TableSession>().table;

    if (cart.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Cart (0)', style: AppTheme.display(28)),
          const SizedBox(height: 48),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                Text('Your cart is empty', style: AppTheme.display(22)),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => context.read<CustomerTabs>().go(CustomerTab.menu),
                  child: const Text('Back to Menu'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Your cart', style: AppTheme.display(28)),
        const SizedBox(height: 2),
        Text(
          '${table == null ? '' : 'Table ${table.tableNumber} · '}${cart.count} ${cart.count == 1 ? 'item' : 'items'}',
          style: const TextStyle(color: AppColors.stone),
        ),
        const SizedBox(height: 16),
        for (final line in cart.lines) ...[
          _LineCard(line: line),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.sand),
          ),
          child: Column(
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Order summary',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              ),
              const SizedBox(height: 8),
              _SummaryRow('Subtotal', formatPrice(cart.total)),
              const SizedBox(height: 4),
              _SummaryRow('Total', formatPrice(cart.total), strong: true),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text('Your order will be reviewed before payment.',
            style: TextStyle(color: AppColors.stone, fontSize: 12)),
        const SizedBox(height: 24),
        OutlinedButton(
          onPressed: () => context.read<CustomerTabs>().go(CustomerTab.menu),
          child: const Text('Continue browsing'),
        ),
      ],
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({required this.line});
  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<Cart>();
    final options = line.optionsSummary;
    return Dismissible(
      key: ObjectKey(line),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => cart.remove(line),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.occupiedBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.occupiedFg),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.sand),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 60,
              height: 60,
              child: ProductImage(imageUrl: line.item.imageUrl, category: line.item.category),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(line.item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (options.isNotEmpty)
                    Text(options, style: const TextStyle(color: AppColors.stone, fontSize: 12)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      QuantityStepper(
                        value: line.quantity,
                        max: line.item.stockQuantity.clamp(1, Cart.maxQuantity),
                        onChanged: (v) => cart.setQuantity(line, v),
                      ),
                      const Spacer(),
                      Text(formatPrice(line.lineTotal),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value, {this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong
        ? const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)
        : const TextStyle(color: AppColors.stone);
    return Row(children: [Text(label, style: style), const Spacer(), Text(value, style: style)]);
  }
}
