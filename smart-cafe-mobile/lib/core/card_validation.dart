import 'package:flutter/services.dart';

/// Simüle ödeme için istemci tarafı kart kontrolleri. Sunucu aynı kuralları
/// tekrar uygular (PaymentService): 16 hane, Luhn, AA/YY, 3 haneli CVV,
/// sonu 0000 olan kart => 402 red.

String digitsOnly(String s) => s.replaceAll(RegExp(r'\D'), '');

bool luhnValid(String number) {
  final d = digitsOnly(number);
  if (d.isEmpty) return false;
  var sum = 0;
  var dbl = false;
  for (var i = d.length - 1; i >= 0; i--) {
    var n = d.codeUnitAt(i) - 48;
    if (dbl) {
      n *= 2;
      if (n > 9) n -= 9;
    }
    sum += n;
    dbl = !dbl;
  }
  return sum % 10 == 0;
}

String? validateCardNumber(String? v) {
  final d = digitsOnly(v ?? '');
  if (d.length != 16) return 'Enter the 16-digit card number.';
  if (!luhnValid(d)) return 'This card number is not valid.';
  return null;
}

String? validateExpiry(String? v, DateTime nowUtc) {
  final m = RegExp(r'^(0[1-9]|1[0-2])/(\d{2})$').firstMatch(v?.trim() ?? '');
  if (m == null) return 'Use MM/YY.';
  final month = int.parse(m.group(1)!);
  final year = 2000 + int.parse(m.group(2)!);
  if (year < nowUtc.year || (year == nowUtc.year && month < nowUtc.month)) {
    return 'This card has expired.';
  }
  return null;
}

String? validateCvv(String? v) => RegExp(r'^\d{3}$').hasMatch(v?.trim() ?? '')
    ? null
    : 'Enter the 3-digit CVV.';

/// "4242424242424242" -> "4242 4242 4242 4242" yazarken.
class CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final d = digitsOnly(newValue.text);
    final capped = d.length > 16 ? d.substring(0, 16) : d;
    final buf = StringBuffer();
    for (var i = 0; i < capped.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(capped[i]);
    }
    final text = buf.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// "1229" -> "12/29" yazarken.
class ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var d = digitsOnly(newValue.text);
    if (d.length > 4) d = d.substring(0, 4);
    // Silerken "12/" kalıntısı takılmasın.
    final deleting = newValue.text.length < oldValue.text.length;
    final text = d.length > 2 || (d.length == 2 && !deleting)
        ? '${d.substring(0, 2)}/${d.substring(2)}'
        : d;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
