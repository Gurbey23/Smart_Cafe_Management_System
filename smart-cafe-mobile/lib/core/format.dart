/// ₺180 ya da ₺180.50
String formatPrice(double v) {
  final whole = v.roundToDouble() == v;
  return '₺${whole ? v.toStringAsFixed(0) : v.toStringAsFixed(2)}';
}

/// Seçenek fiyat farkı: "+₺20"; sıfırsa "+₺0".
String formatDelta(double v) => '+${formatPrice(v)}';

/// Alerjen kodlarının kısa, menüdeki adları (Penpot: "Milk", "Tree nuts").
const allergenLabels = {
  'DAIRY': 'Milk',
  'GLUTEN': 'Gluten',
  'EGGS': 'Eggs',
  'PEANUTS': 'Peanuts',
  'TREE_NUTS': 'Tree nuts',
  'SOY': 'Soy',
};

String allergenLabel(String code, [String? fallback]) =>
    allergenLabels[code] ?? fallback ?? code;
