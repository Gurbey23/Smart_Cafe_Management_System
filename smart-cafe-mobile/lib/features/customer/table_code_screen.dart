import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme.dart';
import '../../state/table_session.dart';
import '../../widgets/brand.dart';
import 'qr_scan_screen.dart';

/// 4 haneli masa kodu (Penpot 03-table-code ve 04-invalid-code).
class TableCodeScreen extends StatefulWidget {
  const TableCodeScreen({super.key});

  @override
  State<TableCodeScreen> createState() => _TableCodeScreenState();
}

class _TableCodeScreenState extends State<TableCodeScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {
          if (_error != null && _code.text.length < 4) _error = null;
        }));
    _focus.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _code.text.length != 4) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<TableSession>().enterWithCode(_code.text);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      setState(() => _error = switch (e.statusCode) {
            404 || 400 => 'Code not found. Check your table and try again.',
            409 => 'This table is reserved. Please ask a staff member.',
            _ => e.message,
          });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Hatalı kodu temizleyip yeniden yazdır.
  void _retry() {
    _code.clear();
    setState(() => _error = null);
    _focus.requestFocus();
  }

  void _useQr() => Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const QrScanScreen()),
      );

  @override
  Widget build(BuildContext context) {
    final invalid = _error != null;
    return Scaffold(
      appBar: AppBar(title: const BrandMark(), automaticallyImplyLeading: true),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Enter your table code.', style: AppTheme.display(24)),
              const SizedBox(height: 8),
              const Text('Find the 4-digit code printed on your table.',
                  style: TextStyle(color: AppColors.stone)),
              const SizedBox(height: 32),
              const Text('Table code', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              _CodeBoxes(
                controller: _code,
                focusNode: _focus,
                invalid: invalid,
                onComplete: _submit,
              ),
              if (invalid) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.occupiedFg)),
              ],
              const SizedBox(height: 32),
              FilledButton(
                onPressed: _busy
                    ? null
                    : invalid
                        ? _retry
                        : (_code.text.length == 4 ? _submit : null),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppColors.espresso),
                      )
                    : Text(invalid ? 'Try again' : 'Continue'),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: _useQr, child: const Text('Use QR code instead')),
              const SizedBox(height: 40),
              const Text(
                'Can’t find your code? Ask a staff member.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.stone, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dört kutu görünümünde tek bir rakam alanı.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({
    required this.controller,
    required this.focusNode,
    required this.invalid,
    required this.onComplete,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool invalid;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    final text = controller.text;
    return GestureDetector(
      onTap: focusNode.requestFocus,
      child: Stack(
        children: [
          // Gerçek giriş alanı görünmez; klavye ve yapıştırma bunun üzerinden.
          Opacity(
            opacity: 0,
            child: SizedBox(
              height: 64,
              child: TextField(
                key: const Key('table-code-input'),
                controller: controller,
                focusNode: focusNode,
                keyboardType: TextInputType.number,
                maxLength: 4,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (v) {
                  if (v.length == 4) onComplete();
                },
                decoration: const InputDecoration(counterText: ''),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: invalid
                            ? AppColors.occupiedFg
                            : (focusNode.hasFocus && i == text.length
                                ? AppColors.espresso
                                : AppColors.border),
                        width: focusNode.hasFocus && i == text.length ? 1.5 : 1,
                      ),
                    ),
                    child: Text(
                      i < text.length ? text[i] : '•',
                      style: AppTheme.display(i < text.length ? 24 : 18).copyWith(
                        color: i < text.length ? AppColors.ink : AppColors.border,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
