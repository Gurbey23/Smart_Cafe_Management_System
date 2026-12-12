import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/smart_cafe_api.dart';
import '../../../core/card_validation.dart';
import '../../../core/format.dart';
import '../../../core/server_clock.dart';
import '../../../core/table_timer.dart';
import '../../../core/theme.dart';
import '../../../models/order.dart';
import '../../../state/customer_tabs.dart';
import '../../../state/orders_state.dart';
import '../../../widgets/brand.dart';
import '../../../widgets/countdown.dart';
import '../../../widgets/order_status.dart';
import '../customer_top_bar.dart';
import 'order_confirmed_screen.dart';

/// Ödeme (Penpot 04-cart-checkout/03-payment, 04-payment-failed,
/// 06-time-expired-payment-timeout). Sipariş UNDER_REVIEW iken üstte amber
/// 5 dk ödeme sayacı görünür; süre dolunca ödeme kapanır.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.orderId});
  final int orderId;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _expiry = TextEditingController();
  final _cvv = TextEditingController();

  bool _paying = false;
  bool _cancelling = false;
  bool _timedOut = false;

  /// 402 sonrası gösterilen red nedeni; null ise red yok.
  String? _declined;
  String? _error;

  @override
  void initState() {
    super.initState();
    final orders = context.read<OrdersState>();
    if (orders.byId(widget.orderId) == null) {
      orders
          .load(widget.orderId)
          .then<void>(
            (_) {},
            onError: (Object e) {
              if (mounted) {
                setState(() => _error = e is ApiException ? e.message : '$e');
              }
            },
          );
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _number, _expiry, _cvv]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pay(Order order) async {
    if (_paying || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _paying = true;
      _declined = null;
      _error = null;
    });
    try {
      final receipt = await context.read<OrdersState>().pay(
        order: order,
        cardNumber: digitsOnly(_number.text),
        expiry: _expiry.text.trim(),
        cvv: _cvv.text.trim(),
        cardHolderName: _name.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrderConfirmedScreen(receipt: receipt),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isPaymentDeclined) {
        setState(() => _declined = e.message);
      } else if (e.isConflict) {
        // Süre dolmuş ya da sipariş zaten ödenmiş: güncel durumu göster.
        await context.read<OrdersState>().refresh();
        if (mounted) setState(() => _error = e.message);
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _cancel(Order order) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: const Text(
          'Your cart stays as it is, so you can order again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep order'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Cancel order',
              style: TextStyle(color: AppColors.occupiedFg),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await context.read<OrdersState>().cancel(order.orderId);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  void _toCart() {
    context.read<CustomerTabs>().go(CustomerTab.cart);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void _toMenu() {
    context.read<CustomerTabs>().go(CustomerTab.menu);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final order = context.watch<OrdersState>().byId(widget.orderId);
    final clock = context.read<SmartCafeApi>().clock;

    Widget body;
    if (order == null) {
      body = Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : Text(
                _error!,
                style: const TextStyle(color: AppColors.occupiedFg),
              ),
      );
    } else if (order.status.trackingStep >= 0) {
      // Başka bir cihazdan/ekrandan ödenmiş.
      body = _Paid(order: order, onMenu: _toMenu);
    } else if (order.status == OrderStatus.underReview && !_timedOut) {
      body = _buildForm(order, clock);
    } else {
      body = _Expired(
        order: order,
        timedOut: _timedOut || order.status == OrderStatus.expired,
        onCart: _toCart,
        onMenu: _toMenu,
      );
    }

    return Scaffold(appBar: const CustomerTopBar(showBack: true), body: body);
  }

  Widget _buildForm(Order order, ServerClock clock) {
    final deadline = order.expiresAt;
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Payment', style: AppTheme.display(28)),
          Text(
            'Order ${order.orderCode} · Table ${order.tableNumber}',
            style: const TextStyle(color: AppColors.stone),
          ),
          const SizedBox(height: 16),
          if (deadline != null)
            Countdown(
              until: deadline,
              clock: clock,
              onExpired: () {
                setState(() => _timedOut = true);
                // Sunucu 30 sn içinde EXPIRED yapar; listeyi tazele.
                context.read<OrdersState>().refresh();
              },
              builder: (context, remaining) =>
                  _PaymentTimerCard(remaining: remaining),
            ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.sand),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Simulated card payment',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
                const SizedBox(height: 12),
                _field(
                  'Cardholder name',
                  _name,
                  key: 'card-name',
                  hint: 'Demo Customer',
                  caps: TextCapitalization.words,
                  formatters: [LengthLimitingTextInputFormatter(80)],
                ),
                _field(
                  'Card number',
                  _number,
                  key: 'card-number',
                  hint: '4242 4242 4242 4242',
                  keyboard: TextInputType.number,
                  formatters: [CardNumberFormatter()],
                  validator: validateCardNumber,
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _field(
                        'Expiry date',
                        _expiry,
                        key: 'card-expiry',
                        hint: 'MM/YY',
                        keyboard: TextInputType.number,
                        formatters: [ExpiryFormatter()],
                        validator: (v) => validateExpiry(v, clock.now()),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field(
                        'CVV',
                        _cvv,
                        key: 'card-cvv',
                        hint: '123',
                        keyboard: TextInputType.number,
                        formatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(3),
                        ],
                        validator: validateCvv,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Demo only. Do not enter real card details.',
            style: TextStyle(color: AppColors.stone, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text(
                'Total to pay',
                style: TextStyle(color: AppColors.stone, fontSize: 16),
              ),
              const Spacer(),
              Text(
                formatPrice(order.totalAmount),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (_declined != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('payment-declined'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.alertBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Payment unsuccessful',
                    style: TextStyle(
                      color: AppColors.alertFg,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const Text(
                    'Try another demo card before time runs out.',
                    style: TextStyle(color: AppColors.alertFg, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _declined!,
                    style: const TextStyle(
                      color: AppColors.stone,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AppColors.occupiedFg)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('pay-button'),
            onPressed: _paying || _cancelling ? null : () => _pay(order),
            child: _paying
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.espresso,
                    ),
                  )
                : Text(
                    _declined != null
                        ? 'Retry payment'
                        : 'Pay ${formatPrice(order.totalAmount)}',
                  ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _paying || _cancelling ? null : () => _cancel(order),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController c, {
    required String key,
    String? hint,
    TextInputType? keyboard,
    List<TextInputFormatter> formatters = const [],
    TextCapitalization caps = TextCapitalization.none,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.stone, fontSize: 13),
        ),
        const SizedBox(height: 4),
        TextFormField(
          key: Key(key),
          controller: c,
          keyboardType: keyboard,
          inputFormatters: formatters,
          textCapitalization: caps,
          autocorrect: false,
          enableSuggestions: false,
          validator: validator,
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    ),
  );
}

/// 5 dk UNDER_REVIEW ödeme sayacı: amber uyarı kartı (#FEF3C7 / #B45309).
class _PaymentTimerCard extends StatelessWidget {
  const _PaymentTimerCard({required this.remaining});
  final Duration remaining;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('payment-timer'),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: AppColors.amberBg,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.timer_outlined, color: AppColors.amberFg),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Payment time remaining',
                style: TextStyle(
                  color: AppColors.amberFg,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Unpaid orders are cancelled automatically.',
                style: TextStyle(color: AppColors.amberFg, fontSize: 12),
              ),
            ],
          ),
        ),
        Text(
          formatRemaining(remaining),
          style: const TextStyle(
            color: AppColors.amberFg,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _Expired extends StatelessWidget {
  const _Expired({
    required this.order,
    required this.timedOut,
    required this.onCart,
    required this.onMenu,
  });
  final Order order;
  final bool timedOut;
  final VoidCallback onCart;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        timedOut ? 'Time expired' : 'Order cancelled',
        style: AppTheme.display(28),
      ),
      Text(
        'Order ${order.orderCode} · Table ${order.tableNumber}',
        style: const TextStyle(color: AppColors.stone),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.sand),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Order cancelled',
              style: TextStyle(
                color: AppColors.occupiedFg,
                fontWeight: FontWeight.w700,
                fontSize: 22,
              ),
            ),
            const SizedBox(height: 8),
            if (timedOut) const Text('Your payment time limit has ended.'),
            const Text('No successful payment was recorded.'),
            const SizedBox(height: 8),
            const Text(
              'Your cart is still there if you want to try again.',
              style: TextStyle(color: AppColors.stone),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      FilledButton(onPressed: onCart, child: const Text('Return to cart')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: onMenu, child: const Text('Back to menu')),
    ],
  );
}

class _Paid extends StatelessWidget {
  const _Paid({required this.order, required this.onMenu});
  final Order order;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text('Already paid', style: AppTheme.display(28)),
      const SizedBox(height: 8),
      Text('Order ${order.orderCode} has been paid.'),
      const SizedBox(height: 24),
      FilledButton(onPressed: onMenu, child: const Text('Back to menu')),
    ],
  );
}
