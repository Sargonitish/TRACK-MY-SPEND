import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:spendtrack/services/upi_qr_parser.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  group('UpiQrParser', () {
    test('parses merchant QR without fixed amount and appends am when unsigned',
        () {
      const raw =
          'upi://pay?pa=store@okhdfcbank&pn=Fresh%20Mart&mc=5411&cu=INR&mode=02';
      final qr = UpiQrParser.parse(raw);

      expect(qr.upiId, 'store@okhdfcbank');
      expect(qr.payeeName, 'Fresh Mart');
      expect(qr.isMerchant, isTrue);
      expect(qr.isSigned, isFalse);
      expect(qr.hasFixedAmount, isFalse);

      final launchUri = UpiQrParser.buildLaunchUri(qr, amountPaise: 24550);
      expect(launchUri, '$raw&am=245.50');
    });

    test('preserves fixed amount QR verbatim and does not overwrite am', () {
      const raw =
          'upi://pay?pa=cafe@okaxis&pn=Brew%20House&mc=5812&am=180.00&cu=INR';
      final qr = UpiQrParser.parse(raw);

      expect(qr.hasFixedAmount, isTrue);
      expect(qr.fixedAmountPaise, 18000);
      expect(qr.isMerchant, isTrue);

      final launchUri = UpiQrParser.buildLaunchUri(qr, amountPaise: 99900);
      expect(launchUri, raw);
    });

    test('preserves signed QR verbatim even when it has no fixed amount', () {
      const raw =
          'upi://pay?pa=merchant@ybl&pn=City%20Metro&mc=4111&orgid=159002&sign=MEUCIQDfakeSig';
      final qr = UpiQrParser.parse(raw);

      expect(qr.isMerchant, isTrue);
      expect(qr.isSigned, isTrue);
      expect(qr.hasFixedAmount, isFalse);

      final launchUri = UpiQrParser.buildLaunchUri(qr, amountPaise: 5000);
      expect(launchUri, raw);
    });

    test('identifies personal QR and builds launch URI with amount and cu=INR',
        () {
      const raw = 'upi://pay?pa=friend@okicici&pn=Rahul%20Sharma';
      final qr = UpiQrParser.parse(raw);

      expect(qr.upiId, 'friend@okicici');
      expect(qr.payeeName, 'Rahul Sharma');
      expect(qr.isMerchant, isFalse);
      expect(qr.isSigned, isFalse);
      expect(qr.hasFixedAmount, isFalse);

      final launchUri = UpiQrParser.buildLaunchUri(qr, amountPaise: 12000);
      expect(launchUri, '$raw&am=120.00&cu=INR');
    });

    test('strips empty am= parameter before adding amount on unsigned QR', () {
      const raw = 'upi://pay?pa=shop@okaxis&pn=Shop&am=&cu=INR';
      final qr = UpiQrParser.parse(raw);
      final launchUri = UpiQrParser.buildLaunchUri(qr, amountPaise: 5500);
      expect(launchUri, 'upi://pay?pa=shop@okaxis&pn=Shop&cu=INR&am=55.00');
    });

    test('rejects invalid or non-UPI QR payloads', () {
      expect(() => UpiQrParser.parse(''), throwsA(isA<UpiQrParseException>()));
      expect(
        () => UpiQrParser.parse('https://example.com/pay'),
        throwsA(isA<UpiQrParseException>()),
      );
      expect(
        () => UpiQrParser.parse('upi://pay?pn=NoVpa'),
        throwsA(isA<UpiQrParseException>()),
      );
      expect(
        () => UpiQrParser.parse('upi://pay?pa=not-a-vpa&pn=Bad'),
        throwsA(isA<UpiQrParseException>()),
      );
    });
  });

  group('Single pending UPI expense lifecycle', () {
    test('retry/fallback updates the same pending record without duplicates',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final db = DatabaseService(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      final store = SpendStore(db: db);
      await store.initialize();

      const qrUri = 'upi://pay?pa=shop@okaxis&pn=Corner%20Shop&mc=5411';

      final first = await store.upsertPendingUpiExpense(
        amountPaise: 15000,
        categoryId: 'food',
        payeeName: 'Corner Shop',
        upiId: 'shop@okaxis',
        rawQrUri: qrUri,
      );

      // Retry / fallback with updated amount or category using the same ID
      final retried = await store.upsertPendingUpiExpense(
        existingExpenseId: first.id,
        amountPaise: 17500,
        categoryId: 'shopping',
        payeeName: 'Corner Shop',
        upiId: 'shop@okaxis',
        rawQrUri: qrUri,
      );

      expect(retried.id, first.id);
      expect(store.pendingExpenses.length, 1);
      expect(store.pendingExpenses.first.amountPaise, 17500);
      expect(store.pendingExpenses.first.categoryId, 'shopping');
      expect(store.todayTotalPaise, 0); // Pending is never counted in totals

      await db.close();
    });
  });
}
