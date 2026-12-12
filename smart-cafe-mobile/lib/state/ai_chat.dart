import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/api/smart_cafe_api.dart';
import '../models/ai.dart';

class ChatMessage {
  ChatMessage.user(this.text, {this.allergens = const []})
      : fromUser = true,
        recommendedIds = const [],
        recommendations = const [],
        allergenChecked = false;

  ChatMessage.assistant(
    this.text, {
    this.recommendedIds = const [],
    this.recommendations = const [],
    this.allergens = const [],
    this.allergenChecked = false,
  }) : fromUser = false;

  final bool fromUser;
  final String text;
  /// Sepete tek dokunuşla eklenecek ürünler (recommendedItemIds).
  final List<int> recommendedIds;

  /// Ad/fiyat gösterimi için; menü önbelleğinde olmayan ürünlerde kullanılır.
  final List<RecommendedItem> recommendations;
  final List<String> allergens;
  final bool allergenChecked;
}

/// POST /api/ai/recommend ve GET /api/ai/history.
class AiChat extends ChangeNotifier {
  AiChat(this._api);

  final SmartCafeApi _api;

  final List<ChatMessage> _messages = [];
  bool _sending = false;
  bool _historyLoaded = false;
  ApiException? _error;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get sending => _sending;
  bool get historyLoaded => _historyLoaded;
  ApiException? get error => _error;

  /// Aynı masa + misafir oturumunun önceki sohbeti (yalnızca metin).
  Future<void> loadHistory(int tableId, String guestSessionId) async {
    if (_historyLoaded) return;
    try {
      final history = await _api.aiHistory(tableId, guestSessionId);
      history.sort((a, b) => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)));
      _messages.insertAll(0, [
        for (final h in history) ...[
          ChatMessage.user(h.userQuery, allergens: h.selectedAllergens),
          ChatMessage.assistant(h.aiResponse, allergens: h.selectedAllergens),
        ],
      ]);
      _historyLoaded = true;
      _error = null;
    } on ApiException catch (e) {
      _error = e;
    }
    notifyListeners();
  }

  Future<void> send({
    required int tableId,
    required String guestSessionId,
    required String query,
    required List<String> allergens,
  }) async {
    final text = query.trim();
    if (text.isEmpty || _sending) return;
    _messages.add(ChatMessage.user(text, allergens: allergens));
    _sending = true;
    _error = null;
    notifyListeners();
    try {
      final r = await _api.recommend(
        tableId: tableId,
        guestSessionId: guestSessionId,
        query: text.length > 500 ? text.substring(0, 500) : text,
        selectedAllergens: allergens,
      );
      _messages.add(ChatMessage.assistant(
        r.reply,
        recommendedIds: r.recommendedItemIds.isNotEmpty
            ? r.recommendedItemIds
            : r.recommendedItems.map((e) => e.itemId).toList(),
        recommendations: r.recommendedItems,
        allergens: r.selectedAllergens,
        allergenChecked: r.allergenChecked,
      ));
    } on ApiException catch (e) {
      _error = e;
    } finally {
      _sending = false;
      notifyListeners();
    }
  }

  void reset() {
    _messages.clear();
    _historyLoaded = false;
    _error = null;
    _sending = false;
    notifyListeners();
  }
}
