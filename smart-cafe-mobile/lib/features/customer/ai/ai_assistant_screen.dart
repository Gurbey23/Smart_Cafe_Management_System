import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/menu.dart';
import '../../../state/ai_chat.dart';
import '../../../state/app_session.dart';
import '../../../state/cart.dart';
import '../../../state/menu_state.dart';
import '../../../state/table_session.dart';
import '../../../widgets/brand.dart';
import '../../../widgets/product_image.dart';
import '../menu/allergen_filter_screen.dart';
import '../menu/product_detail_screen.dart';

const _suggestions = [
  'Something cold and not too sweet',
  'Coffee under 150 kcal',
  'What can I order without milk?',
];

/// AI menü asistanı (Penpot 09-ai-assistant, 10-ai-recommendations).
/// Seçili alerjenler menü filtresiyle ortaktır ve `selectedAllergens` olarak
/// gönderilir; sunucu önerileri alerjene göre keser. Masa süresi bitince
/// yeni soru sorulamaz; önceki sohbet okunabilir kalır.
class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final tableId = context.read<TableSession>().tableId;
      final guest = context.read<AppSession>().guestSessionId;
      final menu = context.read<MenuState>();
      if (menu.neverLoaded) menu.load();
      if (tableId != null) {
        await context.read<AiChat>().loadHistory(tableId, guest);
        _toBottom();
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send(String text) async {
    final table = context.read<TableSession>();
    final tableId = table.tableId;
    if (tableId == null || table.timeUp || text.trim().isEmpty) return;
    _input.clear();
    final chat = context.read<AiChat>();
    final send = chat.send(
      tableId: tableId,
      guestSessionId: context.read<AppSession>().guestSessionId,
      query: text,
      allergens: (context.read<MenuState>().excluded.toList()..sort()),
    );
    _toBottom();
    await send;
    _toBottom();
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<AiChat>();
    final excluded = context.watch<MenuState>().excluded.toList()..sort();
    final empty = chat.messages.isEmpty;
    final timeUp = context.select<TableSession, bool>((t) => t.timeUp);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            children: [
              Text('AI Assistant', style: AppTheme.display(28)),
              const SizedBox(height: 4),
              Text(
                empty ? 'Find something that suits your taste.' : 'Recommendations based on your preferences.',
                style: const TextStyle(color: AppColors.stone),
              ),
              const SizedBox(height: 16),
              if (empty) ...[
                const _Card(
                  title: 'Hello! What are you in the mood for?',
                  body: 'Tell me your preferences, dietary needs or calorie goals.',
                ),
                const SizedBox(height: 20),
                const Text('Try asking', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                const SizedBox(height: 8),
                for (final s in _suggestions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      onPressed: chat.sending || timeUp ? null : () => _send(s),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        side: const BorderSide(color: AppColors.sand),
                        textStyle: const TextStyle(fontWeight: FontWeight.w400, fontSize: 14),
                      ),
                      child: Text(s),
                    ),
                  ),
                const SizedBox(height: 12),
              ],
              for (final m in chat.messages)
                m.fromUser ? _UserBubble(m.text) : _AssistantBlock(message: m),
              if (chat.sending)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Row(children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text('Thinking…', style: TextStyle(color: AppColors.stone)),
                  ]),
                ),
              if (chat.error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(chat.error!.message, style: const TextStyle(color: AppColors.occupiedFg)),
                ),
              const SizedBox(height: 8),
              _AllergenPrefs(excluded: excluded),
            ],
          ),
        ),
        _Composer(
          controller: _input,
          enabled: !chat.sending && !timeUp,
          hint: timeUp
              ? 'Table time is up'
              : empty
                  ? 'Ask about the menu…'
                  : 'Ask a follow-up…',
          onSend: _send,
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.sand),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 6),
            Text(body),
          ],
        ),
      );
}

class _UserBubble extends StatelessWidget {
  const _UserBubble(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.espresso,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(text, style: const TextStyle(color: AppColors.white)),
        ),
      );
}

/// Asistan cevabı + önerilen ürün kartları + uyarı.
class _AssistantBlock extends StatelessWidget {
  const _AssistantBlock({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final menu = context.watch<MenuState>();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.only(right: 32),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.sand),
              ),
              child: Text(message.text),
            ),
          ),
          for (final id in message.recommendedIds) ...[
            const SizedBox(height: 10),
            _RecommendationCard(
              itemId: id,
              item: menu.byId(id),
              fallbackName: message.recommendations.where((r) => r.itemId == id).firstOrNull?.name,
              fallbackPrice: message.recommendations.where((r) => r.itemId == id).firstOrNull?.price,
              fallbackCategory: message.recommendations.where((r) => r.itemId == id).firstOrNull?.category,
            ),
          ],
          if (message.recommendedIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.caramelLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('AI suggestions are not allergy guarantees.',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  SizedBox(height: 2),
                  Text('Ask staff about ingredients and cross-contact.',
                      style: TextStyle(color: AppColors.stone, fontSize: 13)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.itemId,
    required this.item,
    this.fallbackName,
    this.fallbackPrice,
    this.fallbackCategory,
  });

  final int itemId;
  final MenuItem? item;
  final String? fallbackName;
  final double? fallbackPrice;
  final String? fallbackCategory;

  /// Tek dokunuş: varsayılan boyutla 1 adet sepete.
  Future<void> _quickAdd(BuildContext context) async {
    final cart = context.read<Cart>();
    final menu = context.read<MenuState>();
    try {
      final m = item ?? await menu.fetchItem(itemId);
      if (!context.mounted) return;
      if (m.soldOut) {
        showMessage(context, '${m.name} is sold out.');
        return;
      }
      final added = cart.addDefault(m);
      showMessage(context, added == null ? 'Your cart is full.' : '${m.name} added to cart.');
    } on ApiException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  Future<void> _open(BuildContext context) async {
    try {
      final m = item ?? await context.read<MenuState>().fetchItem(itemId);
      if (!context.mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductDetailScreen(item: m)));
    } on ApiException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = item?.name ?? fallbackName ?? 'Item #$itemId';
    final price = item?.price ?? fallbackPrice;
    final soldOut = item?.soldOut ?? false;
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.sand),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: ProductImage(
                  imageUrl: item?.imageUrl,
                  category: item?.category ?? fallbackCategory ?? '',
                ),
              ),
              const SizedBox(width: 12),
              // Ad üstte, fiyat görselin alt hizasında: ad bir ya da iki
              // satır da olsa fiyatlar her kartta aynı yükseklikte durur.
              Expanded(
                child: SizedBox(
                  height: 72,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, height: 1.2),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          if (price != null)
                            Text(
                              formatPrice(price),
                              key: Key('ai-price-$itemId'),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, height: 1.2),
                            ),
                          if (price != null && item != null) const SizedBox(width: 8),
                          if (item != null)
                            Flexible(
                              child: Text(
                                '${item!.calories} kcal',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: AppColors.stone, fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              FilledButton.icon(
                key: Key('ai-add-$itemId'),
                onPressed: soldOut ? null : () => _quickAdd(context),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.add_shopping_cart, size: 18),
                label: Text(soldOut ? 'Sold out' : 'Add'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllergenPrefs extends StatelessWidget {
  const _AllergenPrefs({required this.excluded});
  final List<String> excluded;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.caramelLight,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AllergenFilterScreen()),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Allergen preferences', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        excluded.isEmpty
                            ? 'Manage exclusions in the menu filters.'
                            : 'Excluding: ${excluded.map((c) => allergenLabel(c)).join(', ')}',
                        style: const TextStyle(color: AppColors.stone, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.stone),
              ],
            ),
          ),
        ),
      );
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.hint,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final String hint;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        decoration: const BoxDecoration(
          color: AppColors.cream,
          border: Border(top: BorderSide(color: AppColors.sand)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('ai-input'),
                controller: controller,
                enabled: enabled,
                maxLength: 500,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.send,
                onSubmitted: onSend,
                decoration: InputDecoration(
                  hintText: hint,
                  counterText: '',
                  fillColor: AppColors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('ai-send'),
              tooltip: 'Send',
              onPressed: enabled ? () => onSend(controller.text) : null,
              style: IconButton.styleFrom(backgroundColor: AppColors.espresso),
              icon: const Icon(Icons.arrow_forward, color: AppColors.white),
            ),
          ],
        ),
      );
}
