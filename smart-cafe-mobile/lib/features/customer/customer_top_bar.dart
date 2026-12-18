import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/table_timer.dart';
import '../../core/theme.dart';
import '../../state/table_session.dart';
import '../../widgets/brand.dart';

/// "T03" -> "Table 03"
String tableLabel(String number) =>
    'Table ${number.replaceFirst(RegExp(r'^[Tt]'), '')}';

/// Müşteri üst barı: logo + ortak masa sayacı rozeti + tek seferlik +3 dk.
/// Üstüne açılan sayfalarda [showBack] ile geri oku eklenir; sayaç her
/// müşteri ekranında görünür kalır.
class CustomerTopBar extends StatelessWidget implements PreferredSizeWidget {
  const CustomerTopBar({super.key, this.showBack = false});

  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TableSession>();
    final table = s.table;
    return SafeArea(
      bottom: false,
      child: Container(
        height: 64,
        padding: EdgeInsets.only(left: showBack ? 4 : 16, right: 16),
        decoration: const BoxDecoration(
          color: AppColors.cream,
          border: Border(bottom: BorderSide(color: AppColors.sand)),
        ),
        child: Row(
          children: [
            if (showBack)
              IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            Expanded(
              child: BrandMark(
                trailing: table == null
                    ? const SizedBox.shrink()
                    : s.phase == TimerPhase.hidden
                    ? Text(
                        tableLabel(table.tableNumber),
                        style: const TextStyle(color: AppColors.stone),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _TimerPill(tableNumber: table.tableNumber),
                          if (s.canExtend) ...[
                            const SizedBox(width: 6),
                            const _ExtendButton(),
                          ],
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Amber (normal) / kırmızı (son 1 dk ve süre doldu) hap rozet.
class _TimerPill extends StatefulWidget {
  const _TimerPill({required this.tableNumber});
  final String tableNumber;

  @override
  State<_TimerPill> createState() => _TimerPillState();
}

class _TimerPillState extends State<_TimerPill> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<TableSession>();
    final remaining = s.remaining ?? Duration.zero;
    final red = s.phase != TimerPhase.running;
    final fg = red ? AppColors.alertFg : AppColors.amberFg;
    return Semantics(
      label: 'Table time remaining ${formatRemaining(remaining)}',
      child: Container(
        key: const Key('timer-pill'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: red ? AppColors.alertBg : AppColors.amberBg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.schedule, size: 14, color: fg),
            const SizedBox(width: 4),
            Text(
              '${widget.tableNumber} · ${formatRemaining(remaining)}',
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExtendButton extends StatelessWidget {
  const _ExtendButton();

  Future<void> _extend(BuildContext context) async {
    final s = context.read<TableSession>();
    try {
      await s.extend();
      if (context.mounted) {
        showMessage(context, 'Table time extended by 3 minutes.');
      }
    } on ApiException catch (e) {
      if (!context.mounted) return;
      showMessage(
        context,
        e.isConflict ? 'This table has already been extended once.' : e.message,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.select<TableSession, bool>((s) => s.extending);
    return SizedBox(
      height: 30,
      child: FilledButton(
        key: const Key('extend-button'),
        onPressed: busy ? null : () => _extend(context),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.copper,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: AppColors.copper.withValues(alpha: 0.6),
          disabledForegroundColor: AppColors.white,
          minimumSize: const Size(0, 30),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        child: const Text('+3 min'),
      ),
    );
  }
}

/// Masa süresi (otomatik +3 dk dahil) bitince üst barın altında görünen
/// kırmızı şerit. Sipariş ve ödeme bu andan sonra kapalıdır.
class TableExpiredBanner extends StatelessWidget {
  const TableExpiredBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final up = context.select<TableSession, bool>((s) => s.timeUp);
    if (!up) return const SizedBox.shrink();
    return Container(
      key: const Key('expired-banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: AppColors.alertBg,
        border: Border(left: BorderSide(color: AppColors.alertFg, width: 4)),
      ),
      child: const Text(
        'Table time is up, so ordering is closed. Your waiter has been notified.',
        style: TextStyle(color: AppColors.alertFg, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Şeridi üstüne açılan her müşteri sayfasında da üst barın hemen altına
/// koyar; böylece sayfa geçişlerinde alttaki sayfanın şeridi bir anlığına
/// görünüp kaybolmaz, her ekranda aynı yerde durur.
class WithTableBanner extends StatelessWidget {
  const WithTableBanner({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const TableExpiredBanner(),
      Expanded(child: child),
    ],
  );
}
