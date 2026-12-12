import 'json.dart';

class Allergen {
  Allergen({
    required this.allergenId,
    required this.name,
    required this.badgeCode,
    this.severityNote,
    this.containsTrace = false,
  });

  final int allergenId;
  final String name;

  /// TREE_NUTS, PEANUTS, DAIRY, GLUTEN, SOY, EGGS
  final String badgeCode;
  final String? severityNote;
  final bool containsTrace;

  factory Allergen.fromJson(Json j) => Allergen(
        allergenId: toIntOrNull(j['allergenId']) ?? 0,
        name: j['name'] as String? ?? '',
        badgeCode: j['badgeCode'] as String? ?? '',
        severityNote: j['severityNote'] as String?,
        containsTrace: j['containsTrace'] == true,
      );
}

class MenuItemSize {
  MenuItemSize({
    required this.sizeId,
    required this.sizeCode,
    required this.sizeLabel,
    required this.priceDelta,
    required this.isDefault,
  });

  final int? sizeId;

  /// S / M / L (Espresso: S = Single, M = Double)
  final String sizeCode;
  final String sizeLabel;
  final double priceDelta;
  final bool isDefault;

  factory MenuItemSize.fromJson(Json j) => MenuItemSize(
        sizeId: toIntOrNull(j['sizeId']),
        sizeCode: j['sizeCode'] as String? ?? '',
        sizeLabel: j['sizeLabel'] as String? ?? '',
        priceDelta: toDouble(j['priceDelta']),
        isDefault: j['isDefault'] == true,
      );
}

class MenuAddOn {
  MenuAddOn({
    required this.addonId,
    required this.name,
    required this.addonGroup,
    required this.extraPrice,
    required this.isAvailable,
  });

  final int addonId;
  final String name;
  final String addonGroup;
  final double extraPrice;
  final bool isAvailable;

  factory MenuAddOn.fromJson(Json j) => MenuAddOn(
        addonId: toIntOrNull(j['addonId']) ?? 0,
        name: j['name'] as String? ?? '',
        addonGroup: j['addonGroup'] as String? ?? '',
        extraPrice: toDouble(j['extraPrice']),
        isAvailable: j['isAvailable'] != false,
      );
}

class MenuItem {
  MenuItem({
    required this.itemId,
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    required this.calories,
    required this.ingredients,
    required this.removableIngredients,
    required this.stockQuantity,
    required this.lowStock,
    required this.isAvailable,
    required this.imageUrl,
    required this.sizes,
    required this.addOns,
    required this.allergens,
  });

  final int itemId;
  final String name;
  final String category;
  final double price;
  final String description;
  final int calories;
  final String ingredients;
  final List<String> removableIngredients;
  final int stockQuantity;
  final bool lowStock;
  final bool isAvailable;
  final String? imageUrl;
  final List<MenuItemSize> sizes;
  final List<MenuAddOn> addOns;
  final List<Allergen> allergens;

  /// Tükendi (ör. Almond Croissant): satışa kapalı ya da stok 0.
  bool get soldOut => !isAvailable || stockQuantity <= 0;

  MenuItemSize? get defaultSize {
    if (sizes.isEmpty) return null;
    return sizes.firstWhere((s) => s.isDefault, orElse: () => sizes.first);
  }

  factory MenuItem.fromJson(Json j) => MenuItem(
        itemId: toIntOrNull(j['itemId']) ?? 0,
        name: j['name'] as String? ?? '',
        category: j['category'] as String? ?? '',
        price: toDouble(j['price']),
        description: j['description'] as String? ?? '',
        calories: toIntOrNull(j['calories']) ?? 0,
        ingredients: j['ingredients'] as String? ?? '',
        removableIngredients: toStringList(j['removableIngredients']),
        stockQuantity: toIntOrNull(j['stockQuantity']) ?? 0,
        lowStock: j['lowStock'] == true,
        isAvailable: j['isAvailable'] != false,
        imageUrl: j['imageUrl'] as String?,
        sizes: toList(j['sizes'], MenuItemSize.fromJson),
        addOns: toList(j['addOns'], MenuAddOn.fromJson),
        allergens: toList(j['allergens'], Allergen.fromJson),
      );
}
