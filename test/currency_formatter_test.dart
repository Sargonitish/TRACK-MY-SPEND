import 'package:flutter_test/flutter_test.dart';
import 'package:spendtrack/services/currency_formatter.dart';

void main() {
  group('CurrencyFormatter', () {
    test('parses valid rupee strings to integer paise', () {
      expect(CurrencyFormatter.parseRupeesToPaise('1'), 100);
      expect(CurrencyFormatter.parseRupeesToPaise('250'), 25000);
      expect(CurrencyFormatter.parseRupeesToPaise('99.5'), 9950);
      expect(CurrencyFormatter.parseRupeesToPaise('99.05'), 9905);
      expect(CurrencyFormatter.parseRupeesToPaise('1250.75'), 125075);
      expect(CurrencyFormatter.parseRupeesToPaise('0.50'), 50);
    });

    test('rejects zero, empty, and invalid rupee strings', () {
      expect(CurrencyFormatter.parseRupeesToPaise(''), isNull);
      expect(CurrencyFormatter.parseRupeesToPaise('0'), isNull);
      expect(CurrencyFormatter.parseRupeesToPaise('0.00'), isNull);
      expect(CurrencyFormatter.parseRupeesToPaise('.'), isNull);
      expect(CurrencyFormatter.parseRupeesToPaise('-10'), isNull);
      expect(CurrencyFormatter.parseRupeesToPaise('12.345'), isNull);
      expect(CurrencyFormatter.parseRupeesToPaise('abc'), isNull);
    });

    test('formats paise in Indian Rupee notation', () {
      expect(CurrencyFormatter.formatPaise(0), '₹0');
      expect(CurrencyFormatter.formatPaise(25000), '₹250');
      expect(CurrencyFormatter.formatPaise(125050), '₹1,250.50');
      expect(CurrencyFormatter.formatPaise(12500000), '₹1,25,000');
    });
  });
}
