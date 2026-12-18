import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../state/menu_state.dart';
import '../customer_top_bar.dart';

/// Alerjen dışlama (Penpot 07-allergen-filters). Uygulanınca menü
/// `excludeAllergens` ile yeniden çekilir; AI asistanı da aynı seçimi kullanır.
class AllergenFilterScreen extends StatefulWidget {
  const AllergenFilterScreen({super.key});

  @override
  State<AllergenFilterScreen> createState() => _AllergenFilterScreenState();
}

class _AllergenFilterScreenState extends State<AllergenFilterScreen> {
  late Set<String> _selected;

  @override
  void initState() {
    super.initState();
    final menu = context.read<MenuState>();
    _selected = {...menu.excluded};
    if (menu.allergens.isEmpty) menu.load();
  }

  Future<void> _apply() async {
    final menu = context.read<MenuState>();
    Navigator.of(context).pop();
    await menu.setExcluded(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final allergens = context.watch<MenuState>().allergens;
    return Scaffold(
      appBar: const CustomerTopBar(showBack: true),
      body: WithTableBanner(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Allergen filters', style: AppTheme.display(28)),
            const SizedBox(height: 4),
            const Text(
              'Choose ingredients you want to exclude.',
              style: TextStyle(color: AppColors.stone),
            ),
            const SizedBox(height: 16),
            Material(
              color: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.sand),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        'Exclude allergens',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (allergens.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    for (final (i, a) in allergens.indexed) ...[
                      if (i > 0)
                        const Divider(
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                          color: AppColors.sand,
                        ),
                      CheckboxListTile(
                        key: Key('allergen-${a.badgeCode}'),
                        value: _selected.contains(a.badgeCode),
                        onChanged: (v) => setState(
                          () => v == true
                              ? _selected.add(a.badgeCode)
                              : _selected.remove(a.badgeCode),
                        ),
                        title: Text(allergenLabel(a.badgeCode, a.name)),
                        subtitle: a.severityNote == null
                            ? null
                            : Text(
                                a.severityNote!,
                                style: const TextStyle(
                                  color: AppColors.stone,
                                  fontSize: 12,
                                ),
                              ),
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: AppColors.espresso,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.caramelLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Please tell staff about severe allergies.',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Filters cannot rule out cross-contact.',
                    style: TextStyle(color: AppColors.stone, fontSize: 13),
                  ),
                  Text(
                    '${_selected.length} selected',
                    style: const TextStyle(
                      color: AppColors.stone,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _apply, child: const Text('Apply filters')),
            TextButton(
              onPressed: _selected.isEmpty
                  ? null
                  : () => setState(_selected.clear),
              child: const Text('Clear selection'),
            ),
          ],
        ),
      ),
    );
  }
}
