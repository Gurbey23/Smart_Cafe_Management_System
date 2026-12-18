import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../state/menu_state.dart';
import '../../../state/table_session.dart';
import 'allergen_filter_screen.dart';
import 'product_card.dart';
import 'product_detail_screen.dart';

/// Dijital menü (Penpot 05-digital-menu ve 08-filtered-menu).
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    final menu = context.read<MenuState>();
    _search = TextEditingController(text: menu.query);
    if (menu.neverLoaded) WidgetsBinding.instance.addPostFrameCallback((_) => menu.load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openFilters() => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AllergenFilterScreen()),
      );

  @override
  Widget build(BuildContext context) {
    final menu = context.watch<MenuState>();
    final items = menu.visibleItems;
    final filtered = menu.excluded.isNotEmpty;

    return RefreshIndicator(
      onRefresh: menu.load,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            sliver: SliverList.list(children: [
              Text('Explore the menu', style: AppTheme.display(28)),
              const SizedBox(height: 4),
              Text(
                filtered ? 'Showing items matching your filters.' : 'Freshly made, thoughtfully served.',
                style: const TextStyle(color: AppColors.stone),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('menu-search'),
                controller: _search,
                onChanged: menu.setQuery,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search coffee, desserts, snacks…',
                  fillColor: AppColors.white,
                  prefixIcon: const Icon(Icons.search, color: AppColors.stone),
                  suffixIcon: menu.query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _search.clear();
                            menu.setQuery('');
                          },
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Chip(
                    label: 'All',
                    selected: menu.category == null,
                    onTap: () => menu.setCategory(null),
                  ),
                  for (final c in menu.categories)
                    _Chip(
                      label: categoryLabel(c),
                      selected: menu.category == c,
                      onTap: () => menu.setCategory(menu.category == c ? null : c),
                    ),
                  _Chip(
                    key: const Key('allergen-filters-chip'),
                    label: filtered ? 'Allergen filters (${menu.excluded.length})' : 'Allergen filters',
                    icon: Icons.tune,
                    selected: false,
                    onTap: _openFilters,
                  ),
                ],
              ),
              if (filtered) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final code in menu.excluded.toList()..sort())
                      InputChip(
                        label: Text('No ${allergenLabel(code).toLowerCase()}'),
                        onDeleted: () => menu.removeExcluded(code),
                        backgroundColor: AppColors.espresso,
                        labelStyle: const TextStyle(color: AppColors.white, fontSize: 13),
                        deleteIconColor: AppColors.white,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                      ),
                    TextButton(
                      onPressed: () => menu.setExcluded({}),
                      child: const Text('Clear all'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const _Notice(
                  title: 'Filters active · Check with staff',
                  body: 'Cross-contact may still occur.',
                ),
              ],
              const SizedBox(height: 8),
            ]),
          ),
          if (menu.loading && menu.allItems.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (menu.error != null && menu.allItems.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _Message(
                text: menu.error!.message,
                action: 'Try again',
                onAction: menu.load,
              ),
            )
          else if (items.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: _Message(text: 'No items match your filters.'),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) => ProductCard(
                  item: items[i],
                  onOpen: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ProductDetailScreen(item: items[i]),
                  )),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Center(
                child: TextButton(
                  onPressed: context.read<TableSession>().leave,
                  child: const Text('Leave table', style: TextStyle(color: AppColors.stone)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.espresso : AppColors.white,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? AppColors.espresso : AppColors.sand),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: selected ? AppColors.white : AppColors.ink),
                  const SizedBox(width: 6),
                ],
                Text(label,
                    style: TextStyle(
                      color: selected ? AppColors.white : AppColors.ink,
                      fontSize: 13,
                    )),
              ],
            ),
          ),
        ),
      );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.caramelLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(body, style: const TextStyle(color: AppColors.stone, fontSize: 13)),
          ],
        ),
      );
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.stone)),
            if (action != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      );
}
