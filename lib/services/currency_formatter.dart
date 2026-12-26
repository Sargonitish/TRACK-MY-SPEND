import 'package:intl/intl.dart';

class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _wholeFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _decimalFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  /// Formats integer paise in Indian numbering format (for example ₹1,25,400 or ₹1,250.50).
  static String formatPaise(int paise, {bool alwaysShowDecimals = false}) {
    final rupees = paise / 100.0;
    if (!alwaysShowDecimals && paise % 100 == 0) {
      return _wholeFormat.format(rupees);
    }
    return _decimalFormat.format(rupees);
  }

  /// Parses a rupee string (such as "120", "120.5", "120.50") into integer paise.
  /// Returns null if invalid or less than or equal to 0.
  static int? parseRupeesToPaise(String raw) {
    final cleaned = raw.trim().replaceAll(',', '');
    if (cleaned.isEmpty || cleaned == '.') return null;

    final pattern = RegExp(r'^\d+(\.\d{0,2})?$');
    if (!pattern.hasMatch(cleaned)) return null;

    final parts = cleaned.split('.');
    final wholeRupees = int.tryParse(parts[0]);
    if (wholeRupees == null) return null;

    int paisePart = 0;
    if (parts.length == 2 && parts[1].isNotEmpty) {
      final padded = parts[1].padRight(2, '0');
      paisePart = int.tryParse(padded) ?? 0;
    }

    final totalPaise = wholeRupees * 100 + paisePart;
    if (totalPaise <= 0) return null;
    return totalPaise;
  }

  /// Converts integer paise to a clean editable string for the keypad.
  static String paiseToInputString(int paise) {
    if (paise <= 0) return '';
    if (paise % 100 == 0) {
      return (paise ~/ 100).toString();
    }
    final whole = paise ~/ 100;
    final rem = (paise % 100).toString().padLeft(2, '0');
    return '$whole.$rem';
  }
}
