import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/menu.dart';
import '../../../state/cart.dart';
import '../../../widgets/brand.dart';
import '../../../widgets/product_image.dart';
import '../customer_top_bar.dart';
import 'product_card.dart';

/// Ekstralar gruplanır; "Milk options" tek seçimli (varsayılan inek sütü),
/// diğer gruplar çok seçimli.
const milkGroup = 'Milk options';

/// Ürün detayı (Penpot 06-product-details). Seçenekler tamamen API'den gelir:
/// `sizes`, `addOns`, `removableIngredients`.
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.item});

  final MenuItem item;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  MenuItemSize? _size;
  MenuAddOn? _milk;
  final Set<int> _extras = {};
  final Set<String> _removed = {};
  int _qty = 1;

  MenuItem get item => widget.item;

  List<MenuAddOn> get _available => item.addOns.where((a) => a.isAvailable).toList();
  List<MenuAddOn> get _milks => _available.where((a) => a.addonGroup == milkGroup).toList();
  List<MenuAddOn> get _others => _available.where((a) => a.addonGroup != milkGroup).toList();

  @override
  void initState() {
    super.initState();
    _size = item.defaultSize;
  }

  CartLine _line() => CartLine(
        item: item,
        size: _size,
        addOns: [?_milk, ..._others.where((a) => _extras.contains(a.addonId))],
        removed: item.removableIngredients.where(_removed.contains).toList(),
        quantity: _qty,
      );

  void _addToCart() {
    final added = context.read<Cart>().add(_line());
    if (added == null) {
      showMessage(context, 'Your cart is full (${Cart.maxLines} items).');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('${item.name} added to cart.')));
  }

  @override
  Widget build(BuildContext context) {
    final line = _line();
    final maxQty = item.stockQuantity.clamp(1, Cart.maxQuantity);
    return Scaffold(
      appBar: const CustomerTopBar(showBack: true),
      body: WithTableBanner(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(item.name, style: AppTheme.display(28)),
          const SizedBox(height: 2),
          Text('${categoryLabel(item.category)} / Product details',
              style: const TextStyle(color: AppColors.stone)),
          const SizedBox(height: 16),
          SizedBox(
            height: 190,
            child: ProductImage(imageUrl: item.imageUrl, category: item.category, radius: 12),
          ),
          const SizedBox(height: 16),
          Text(formatPrice(line.unitPrice),
              key: const Key('detail-unit-price'),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(item.description),
          const SizedBox(height: 4),
          Text(itemMeta(item), style: const TextStyle(color: AppColors.stone, fontSize: 13)),
          if (item.lowStock && !item.soldOut)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Only ${item.stockQuantity} left',
                  style: const TextStyle(color: AppColors.amberFg, fontSize: 13)),
            ),
          if (item.sizes.isNotEmpty) ...[
            const _Section('Size'),
            _Options(children: [
              for (final s in item.sizes)
                _Option(
                  label: '${s.sizeLabel} ${formatDelta(s.priceDelta)}',
                  selected: _size?.sizeCode == s.sizeCode,
                  onTap: () => setState(() => _size = s),
                ),
            ]),
          ],
          if (_milks.isNotEmpty) ...[
            const _Section('Milk choice'),
            _Options(children: [
              _Option(
                label: 'Whole milk',
                selected: _milk == null,
                onTap: () => setState(() => _milk = null),
              ),
              for (final m in _milks)
                _Option(
                  label: '${m.name.replaceAll(' Milk', ' milk')} ${formatDelta(m.extraPrice)}',
                  selected: _milk?.addonId == m.addonId,
                  onTap: () => setState(() => _milk = m),
                ),
            ]),
          ],
          if (_others.isNotEmpty) ...[
            const _Section('Extras'),
            _Options(children: [
              for (final a in _others)
                _Option(
                  label: '${a.name} ${formatDelta(a.extraPrice)}',
                  selected: _extras.contains(a.addonId),
                  onTap: () => setState(() =>
                      _extras.contains(a.addonId) ? _extras.remove(a.addonId) : _extras.add(a.addonId)),
                ),
            ]),
          ],
          if (item.removableIngredients.isNotEmpty) ...[
            const _Section('Remove ingredients'),
            _Options(children: [
              for (final r in item.removableIngredients)
                _Option(
                  label: 'No $r',
                  selected: _removed.contains(r),
                  onTap: () => setState(() => _removed.contains(r) ? _removed.remove(r) : _removed.add(r)),
                ),
            ]),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              const Text('Quantity', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const Spacer(),
              QuantityStepper(
                value: _qty,
                min: 1,
                max: maxQty,
                onChanged: (v) => setState(() => _qty = v),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('add-to-cart'),
            onPressed: item.soldOut ? null : _addToCart,
            child: Text(item.soldOut
                ? 'Sold out'
                : 'Add to cart · ${formatPrice(line.lineTotal)}'),
          ),
          const SizedBox(height: 8),
          const Text('Final price is confirmed when your order is placed.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.stone, fontSize: 12)),
        ],
      )),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      );
}

class _Options extends StatelessWidget {
  const _Options({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: children);
}

class _Option extends StatelessWidget {
  const _Option({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? AppColors.espresso : AppColors.white,
          shape: StadiumBorder(
            side: BorderSide(color: selected ? AppColors.espresso : AppColors.sand),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(label,
                  style: TextStyle(
                    color: selected ? AppColors.white : AppColors.ink,
                    fontSize: 13,
                  )),
            ),
          ),
        ),
      );
}

/// − 1 + adet seçici (detay ve sepet).
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = Cart.maxQuantity,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.sand),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Decrease',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove, size: 18),
              onPressed: value > min ? () => onChanged(value - 1) : null,
            ),
            SizedBox(
              width: 24,
              child: Text('$value',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            IconButton(
              tooltip: 'Increase',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add, size: 18),
              onPressed: value < max ? () => onChanged(value + 1) : null,
            ),
          ],
        ),
      );
}
