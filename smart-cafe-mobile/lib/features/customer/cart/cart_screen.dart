import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/order.dart';
import '../../../state/cart.dart';
import '../../../state/customer_tabs.dart';
import '../../../state/menu_state.dart';
import '../../../state/orders_state.dart';
import '../../../state/table_session.dart';
import '../../../widgets/brand.dart';
import '../../../widgets/product_image.dart';
import '../checkout/payment_screen.dart';
import '../menu/product_detail_screen.dart';

/// Sepet (Penpot 04-cart-checkout/01-shopping-cart ve empty-cart).
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final TextEditingController _note;
  late final Cart _cart;

  @override
  void initState() {
    super.initState();
    _cart = context.read<Cart>();
    _note = TextEditingController(text: _cart.note);
    // Ödeme sonrası not sıfırlanınca alan da boşalsın.
    _cart.addListener(_syncNote);
  }

  void _syncNote() {
    if (_note.text != _cart.note) _note.text = _cart.note;
  }

  @override
  void dispose() {
    _cart.removeListener(_syncNote);
    _note.dispose();
    super.dispose();
  }

  void _openPayment(int orderId) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => PaymentScreen(orderId: orderId)));

  Future<void> _checkout() async {
    final orders = context.read<OrdersState>();
    final cart = context.read<Cart>();
    final pending = orders.awaitingPayment;
    if (pending != null) {
      _openPayment(pending.orderId);
      return;
    }
    try {
      final order = await orders.placeOrder(note: cart.note);
      if (mounted) _openPayment(order.orderId);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isOutOfStock) {
        await _outOfStock(e.outOfStockItem);
        return;
      }
      if (e.isConflict && !context.read<TableSession>().timeUp) {
        // Başka cihaz/sekmeden açılmış ödeme bekleyen sipariş var: ona dön.
        await orders.refresh();
        final p = orders.awaitingPayment;
        if (p != null && mounted) {
          showMessage(context, 'Finish paying your previous order first.');
          _openPayment(p.orderId);
          return;
        }
      }
      if (mounted) showMessage(context, e.message);
    }
  }

  /// Başka misafir son adetleri sipariş etti: ham 409 yerine açık bir
  /// uyarı; menü stokları yenilenir ki adet seçici doğru sınırı göstersin.
  Future<void> _outOfStock(String? item) async {
    unawaited(context.read<MenuState>().load());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('out-of-stock-dialog'),
        title: const Text('Out of stock'),
        content: Text(
          '${item ?? 'An item in your cart'} is no longer available in the '
          'quantity you chose. Another guest may have just ordered the last '
          'ones. Please remove it or lower the quantity.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<Cart>();
    final orders = context.watch<OrdersState>();
    final session = context.watch<TableSession>();
    final table = session.table;
    final timeUp = session.timeUp;
    final pending = orders.awaitingPayment;

    if (cart.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Cart (0)', style: AppTheme.display(28)),
          if (pending != null) ...[
            const SizedBox(height: 16),
            _PendingCard(
              order: pending,
              onPay: () => _openPayment(pending.orderId),
            ),
          ],
          const SizedBox(height: 32),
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
                  onPressed: () =>
                      context.read<CustomerTabs>().go(CustomerTab.menu),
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
        if (pending != null) ...[
          const SizedBox(height: 16),
          _PendingCard(
            order: pending,
            onPay: () => _openPayment(pending.orderId),
          ),
        ],
        const SizedBox(height: 16),
        for (final line in cart.lines) ...[
          _LineCard(line: line),
          const SizedBox(height: 12),
        ],
        _NoteField(controller: _note, onChanged: cart.setNote),
        const SizedBox(height: 12),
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
                child: Text(
                  'Order summary',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ),
              const SizedBox(height: 8),
              _SummaryRow('Subtotal', formatPrice(cart.total)),
              const SizedBox(height: 4),
              _SummaryRow('Total', formatPrice(cart.total), strong: true),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          timeUp
              ? OrdersState.tableTimeUpMessage
              : 'You will have 5 minutes to pay once the order is placed.',
          key: const Key('checkout-note'),
          style: TextStyle(
            color: timeUp ? AppColors.alertFg : AppColors.stone,
            fontSize: 12,
            fontWeight: timeUp ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('checkout'),
          onPressed: orders.placing || pending != null || timeUp
              ? null
              : _checkout,
          child: orders.placing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.espresso,
                  ),
                )
              : const Text('Proceed to checkout'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => context.read<CustomerTabs>().go(CustomerTab.menu),
          child: const Text('Continue browsing'),
        ),
      ],
    );
  }
}

/// Ödeme bekleyen sipariş varken yeni sipariş açılamaz (backend kuralı);
/// önce ödenmesi ya da iptal edilmesi gerekir.
class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.order, required this.onPay});
  final Order order;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.amberBg,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Order ${order.orderCode} is awaiting payment',
                style: const TextStyle(
                  color: AppColors.amberFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                formatPrice(order.totalAmount),
                style: const TextStyle(color: AppColors.amberFg),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: onPay,
          child: const Text(
            'Pay now',
            style: TextStyle(color: AppColors.amberFg),
          ),
        ),
      ],
    ),
  );
}

/// Sipariş notu: en fazla 200 karakter; sağ üstte soluk gri canlı sayaç.
class _NoteField extends StatelessWidget {
  const _NoteField({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Note for the barista',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, v, _) => Text(
                '${v.text.length}/${Cart.noteMaxLength}',
                key: const Key('note-counter'),
                style: const TextStyle(color: AppColors.stone, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('note-input'),
          controller: controller,
          onChanged: onChanged,
          // Sabit yükseklik: yazdıkça büyümez, uzun not alanın içinde kayar.
          minLines: 4,
          maxLines: 4,
          // Backend Java karakteriyle (UTF-16) sayar; Dart String.length de
          // UTF-16'dır, bu yüzden sınır burada da aynı birimle uygulanır.
          inputFormatters: [_Utf16LengthLimit(Cart.noteMaxLength)],
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'e.g. Less ice, please',
            fillColor: AppColors.white,
          ),
        ),
      ],
    );
  }
}

class _Utf16LengthLimit extends TextInputFormatter {
  _Utf16LengthLimit(this.max);
  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.length <= max) return newValue;
    // Sınırı aşan yazma/yapıştırma engellenir; yapıştırılan uzun metin kırpılır.
    if (oldValue.text.length >= max) return oldValue;
    var cut = newValue.text.substring(0, max);
    // Bir emoji yarıda kalmasın (yalnız yüksek vekil kalırsa at).
    final last = cut.codeUnitAt(cut.length - 1);
    if (last >= 0xD800 && last <= 0xDBFF) {
      cut = cut.substring(0, cut.length - 1);
    }
    return TextEditingValue(
      text: cut,
      selection: TextSelection.collapsed(offset: cut.length),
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
              child: ProductImage(
                imageUrl: line.item.imageUrl,
                category: line.item.category,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.item.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (options.isNotEmpty)
                    Text(
                      options,
                      style: const TextStyle(
                        color: AppColors.stone,
                        fontSize: 12,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      QuantityStepper(
                        value: line.quantity,
                        max: line.item.stockQuantity.clamp(1, Cart.maxQuantity),
                        onChanged: (v) => cart.setQuantity(line, v),
                      ),
                      const Spacer(),
                      Text(
                        formatPrice(line.lineTotal),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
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
    return Row(
      children: [
        Text(label, style: style),
        const Spacer(),
        Text(value, style: style),
      ],
    );
  }
}
