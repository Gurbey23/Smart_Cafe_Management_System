import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme.dart';
import '../../state/table_session.dart';
import '../../widgets/brand.dart';
import 'table_code_screen.dart';

/// QR içeriğinden masa token'ını çıkarır.
/// Düz token ("QR_T03_2615") ya da `?qr=` / `?qrToken=` / `?token=` içeren
/// bir bağlantı kabul edilir.
String? parseQrToken(String? raw) {
  final v = raw?.trim();
  if (v == null || v.isEmpty) return null;
  final uri = Uri.tryParse(v);
  if (uri != null && uri.hasScheme) {
    for (final key in const ['qrToken', 'qr', 'token']) {
      final t = uri.queryParameters[key];
      if (t != null && t.isNotEmpty) return t;
    }
    return uri.pathSegments.isNotEmpty ? uri.pathSegments.last : null;
  }
  return v.length > 100 ? null : v;
}

/// Masa QR'ını tara (Penpot 02-qr-scanner).
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _busy = false;
  String? _error;

  /// Geçersiz çıkan kod kamerada durdukça tekrar tekrar gönderilmesin.
  String? _rejected;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    final token = capture.barcodes
        .map((b) => parseQrToken(b.rawValue))
        .firstWhere((t) => t != null, orElse: () => null);
    if (token == null || token == _rejected) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<TableSession>().enterWithQr(token);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (!mounted) return;
      _rejected = token;
      setState(() => _error = e.isNotFound || e.statusCode == 400
          ? 'This QR code doesn’t belong to an active table.'
          : e.isConflict
              ? 'This table is reserved. Please ask a staff member.'
              : e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _enterCode() => Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const TableCodeScreen()),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const BrandMark()),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Scan table QR code', style: AppTheme.display(24)),
              const SizedBox(height: 4),
              const Text('Align the code inside the frame.',
                  style: TextStyle(color: AppColors.stone)),
              const SizedBox(height: 24),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: AppColors.ink,
                        child: MobileScanner(
                          controller: _scanner,
                          onDetect: _onDetect,
                          errorBuilder: (context, error) => const _CameraMessage(
                            'Camera access is required to scan.\nYou can enter the table code instead.',
                          ),
                        ),
                      ),
                      const CustomPaint(painter: _FramePainter()),
                      if (_busy)
                        const Center(
                          child: CircularProgressIndicator(color: AppColors.white),
                        ),
                    ],
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.occupiedFg)),
              ],
              const SizedBox(height: 24),
              OutlinedButton(onPressed: _enterCode, child: const Text('Enter Table Code')),
              const SizedBox(height: 12),
              const Text('Camera access is required to scan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.stone, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.white)),
        ),
      );
}

/// Dört köşe vizör çizgisi.
class _FramePainter extends CustomPainter {
  const _FramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide * 0.75;
    final r = Rect.fromCenter(center: size.center(Offset.zero), width: side, height: side);
    const arm = 28.0;
    final p = Paint()
      ..color = AppColors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    for (final (corner, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(corner, corner.translate(arm * dx, 0), p);
      canvas.drawLine(corner, corner.translate(0, arm * dy), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
