import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/table_session.dart';

/// Masa bildirimlerini (ör. otomatik +3 dk) hangi sekme ya da sayfa açık
/// olursa olsun ekranın tepesinden aşağı kayan bir şeritle gösterir.
/// Şerit 5 sn durur, sonra solarak kaybolur; sağ üstteki çarpı beklemeden
/// kapatır. Navigator'ın üstünde durduğu için açılan sayfalar onu örtmez.
class TableNoticeHost extends StatefulWidget {
  const TableNoticeHost({super.key, required this.child});

  final Widget child;

  static const hold = Duration(seconds: 5);
  static const slideIn = Duration(milliseconds: 350);
  static const fadeOut = Duration(milliseconds: 600);

  @override
  State<TableNoticeHost> createState() => _TableNoticeHostState();
}

class _TableNoticeHostState extends State<TableNoticeHost>
    with TickerProviderStateMixin {
  late final AnimationController _slide;
  late final AnimationController _fade;
  StreamSubscription<String>? _sub;
  Timer? _hold;
  String? _text;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController(
      vsync: this,
      duration: TableNoticeHost.slideIn,
    );
    _fade = AnimationController(
      vsync: this,
      duration: TableNoticeHost.fadeOut,
      value: 1,
    );
    _sub = context.read<TableSession>().notices.listen(_show);
  }

  void _show(String text) {
    if (!mounted) return;
    _hold?.cancel();
    setState(() => _text = text);
    _fade.value = 1;
    _slide.forward(from: 0);
    _hold = Timer(TableNoticeHost.slideIn + TableNoticeHost.hold, _dismiss);
  }

  void _dismiss() {
    _hold?.cancel();
    if (_text == null) return;
    _fade.reverse().whenComplete(() {
      if (mounted && _fade.value == 0) setState(() => _text = null);
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    _sub?.cancel();
    _slide.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _text;
    return Stack(
      children: [
        widget.child,
        if (text != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: SlideTransition(
                  position:
                      Tween(
                        begin: const Offset(0, -1.6),
                        end: Offset.zero,
                      ).animate(
                        CurvedAnimation(
                          parent: _slide,
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                  child: FadeTransition(
                    opacity: _fade,
                    child: _NoticeCard(text: text, onClose: _dismiss),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Material(
      key: const Key('table-notice'),
      color: AppColors.amberBg,
      elevation: 6,
      shadowColor: AppColors.espresso.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.amberFg, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(Icons.more_time, color: AppColors.amberFg),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  text,
                  style: const TextStyle(
                    color: AppColors.amberFg,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
            ),
            // Navigator'ın üstünde Overlay yok; Tooltip'li IconButton
            // yerine düz dokunma alanı.
            Semantics(
              button: true,
              label: 'Close',
              child: InkResponse(
                key: const Key('table-notice-close'),
                onTap: onClose,
                radius: 22,
                child: const SizedBox(
                  width: 40,
                  height: 32,
                  child: Icon(Icons.close, color: AppColors.amberFg, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
