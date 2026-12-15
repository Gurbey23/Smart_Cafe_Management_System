import 'json.dart';

class RecommendedItem {
  RecommendedItem({
    required this.itemId,
    required this.name,
    required this.category,
    required this.price,
    required this.calories,
    required this.imageUrl,
  });

  final int itemId;
  final String name;
  final String category;
  final double price;
  final int calories;
  final String? imageUrl;

  factory RecommendedItem.fromJson(Json j) => RecommendedItem(
        itemId: toIntOrNull(j['itemId']) ?? 0,
        name: j['name'] as String? ?? '',
        category: j['category'] as String? ?? '',
        price: toDouble(j['price']),
        calories: toIntOrNull(j['calories']) ?? 0,
        imageUrl: j['imageUrl'] as String?,
      );
}

/// POST /api/ai/recommend cevabı.
class AiRecommendation {
  AiRecommendation({
    required this.logId,
    required this.reply,
    required this.recommendedItemIds,
    required this.recommendedItems,
    required this.selectedAllergens,
    required this.allergenChecked,
    required this.createdAt,
  });

  final int? logId;
  final String reply;
  final List<int> recommendedItemIds;
  final List<RecommendedItem> recommendedItems;
  final List<String> selectedAllergens;
  final bool allergenChecked;
  final DateTime? createdAt;

  factory AiRecommendation.fromJson(Json j) => AiRecommendation(
        logId: toIntOrNull(j['logId']),
        reply: j['reply'] as String? ?? '',
        recommendedItemIds: j['recommendedItemIds'] is List
            ? (j['recommendedItemIds'] as List).map(toIntOrNull).whereType<int>().toList()
            : const [],
        recommendedItems: toList(j['recommendedItems'], RecommendedItem.fromJson),
        selectedAllergens: toStringList(j['selectedAllergens']),
        allergenChecked: j['allergenChecked'] == true,
        createdAt: toDate(j['createdAt']),
      );
}

/// GET /api/ai/history satırı.
class AiChatHistoryItem {
  AiChatHistoryItem({
    required this.logId,
    required this.userQuery,
    required this.aiResponse,
    required this.selectedAllergens,
    required this.createdAt,
  });

  final int? logId;
  final String userQuery;
  final String aiResponse;
  final List<String> selectedAllergens;
  final DateTime? createdAt;

  factory AiChatHistoryItem.fromJson(Json j) => AiChatHistoryItem(
        logId: toIntOrNull(j['logId']),
        userQuery: j['userQuery'] as String? ?? '',
        aiResponse: j['aiResponse'] as String? ?? '',
        selectedAllergens: toStringList(j['selectedAllergens']),
        createdAt: toDate(j['createdAt']),
      );
}
