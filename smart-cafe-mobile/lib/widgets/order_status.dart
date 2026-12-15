import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/order.dart';

extension OrderStatusUi on OrderStatus {
  String get label => switch (this) {
    OrderStatus.underReview => 'Awaiting payment',
    OrderStatus.paid => 'Paid',
    OrderStatus.preparing => 'Preparing',
    OrderStatus.ready => 'Ready',
    OrderStatus.served => 'Served',
    OrderStatus.cancelled => 'Cancelled',
    OrderStatus.expired => 'Expired',
    OrderStatus.unknown => 'Unknown',
  };

  (Color bg, Color fg) get colors => switch (this) {
    OrderStatus.underReview ||
    OrderStatus.preparing => (AppColors.amberBg, AppColors.amberFg),
    OrderStatus.paid => (AppColors.reservedBg, AppColors.reservedFg),
    OrderStatus.ready => (AppColors.vacantBg, AppColors.vacantFg),
    OrderStatus.served => (AppColors.sand, AppColors.stone),
    OrderStatus.cancelled ||
    OrderStatus.expired => (AppColors.occupiedBg, AppColors.occupiedFg),
    OrderStatus.unknown => (AppColors.sand, AppColors.stone),
  };

  /// Takip adımındaki sırası (0-3); ödeme öncesi/iptal için -1.
  int get trackingStep => switch (this) {
    OrderStatus.paid => 0,
    OrderStatus.preparing => 1,
    OrderStatus.ready => 2,
    OrderStatus.served => 3,
    _ => -1,
  };
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = status.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12),
      ),
    );
  }
}

const _steps = [
  ('Paid', 'Payment confirmed'),
  ('Preparing', 'The barista is preparing your order'),
  ('Ready', 'Waiting for delivery'),
  ('Served', 'Delivered to your table'),
];

/// Yatay adım göstergesi (Penpot my-orders): ✓ — 2 — 3 — 4
class OrderProgressBar extends StatelessWidget {
  const OrderProgressBar({super.key, required this.status});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final current = status.trackingStep;
    return Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 22),
                color: i <= current ? AppColors.success : AppColors.sand,
              ),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Dot(index: i, current: current),
              const SizedBox(height: 6),
              Text(
                _steps[i].$1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: i == current ? FontWeight.w700 : FontWeight.w400,
                  color: i <= current ? AppColors.ink : AppColors.stone,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.index, required this.current});
  final int index;
  final int current;

  @override
  Widget build(BuildContext context) {
    final done =
        index < current || (index == current && index == _steps.length - 1);
    final active = index == current && !done;
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? AppColors.success
            : active
            ? AppColors.espresso
            : AppColors.caramelLight,
      ),
      child: done
          ? const Icon(Icons.check, size: 14, color: AppColors.white)
          : Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: active ? AppColors.white : AppColors.stone,
              ),
            ),
    );
  }
}

/// Dikey takip listesi (Penpot 07-order-tracking).
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.status});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final current = status.trackingStep;
    return Column(
      children: [
        for (var i = 0; i < _steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= current
                        ? AppColors.success
                        : AppColors.caramelLight,
                  ),
                  child: i < current || (i == current && i == _steps.length - 1)
                      ? const Icon(
                          Icons.check,
                          size: 14,
                          color: AppColors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _steps[i].$1,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: i <= current ? AppColors.ink : AppColors.stone,
                        ),
                      ),
                      Text(
                        _steps[i].$2,
                        style: const TextStyle(
                          color: AppColors.stone,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i == current && i < _steps.length - 1)
                  const Text(
                    'Now',
                    style: TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
