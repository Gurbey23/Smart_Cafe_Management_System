import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Penpot'taki "Smart Café" logosu: espresso daire içinde fincan + yazı.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.trailing});

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: AppColors.espresso,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.coffee_outlined, color: AppColors.white, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text('Smart Café',
              style: AppTheme.display(18),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
        ?trailing,
      ],
    );
  }
}

class FooterNote extends StatelessWidget {
  const FooterNote({super.key});

  @override
  Widget build(BuildContext context) => const Text(
        'Smart Café  •  Table service',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.stone, fontSize: 12),
      );
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
