import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/server_clock.dart';

/// Sunucu zamanına ([until]) kalan süreyi saniyede birkaç kez yeniden çizer.
/// Süre bittiğinde [onExpired] bir kez çağrılır.
class Countdown extends StatefulWidget {
  const Countdown({
    super.key,
    required this.until,
    required this.clock,
    required this.builder,
    this.onExpired,
  });

  final DateTime until;
  final ServerClock clock;
  final Widget Function(BuildContext context, Duration remaining) builder;
  final VoidCallback? onExpired;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _tick;
  bool _fired = false;

  Duration get _remaining {
    final r = widget.clock.until(widget.until);
    return r.isNegative ? Duration.zero : r;
  }

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      setState(() {});
      if (!_fired && _remaining == Duration.zero) {
        _fired = true;
        widget.onExpired?.call();
      }
    });
  }

  @override
  void didUpdateWidget(covariant Countdown old) {
    super.didUpdateWidget(old);
    if (old.until != widget.until) _fired = false;
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _remaining);
}
