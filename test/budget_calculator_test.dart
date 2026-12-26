import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/services/budget_calculator.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  group('BudgetCalculator.computeSafeToSpendToday', () {
    test('returns null when monthly budget is unset or zero', () {
      expect(
        BudgetCalculator.computeSafeToSpendToday(
          monthlyBudgetPaise: null,
          monthConfirmedPaise: 50000,
          now: DateTime(2026, 12, 26),
        ),
        isNull,
      );
      expect(
        BudgetCalculator.computeSafeToSpendToday(
          monthlyBudgetPaise: 0,
          monthConfirmedPaise: 0,
          now: DateTime(2026, 12, 26),
        ),
        isNull,
      );
    });

    test('divides remaining monthly budget by days left including today', () {
      // Dec 26 of 31-day month -> 6 days left (26, 27, 28, 29, 30, 31)
      final info = BudgetCalculator.computeSafeToSpendToday(
        monthlyBudgetPaise: 1000000, // ₹10,000
        monthConfirmedPaise: 400000, // ₹4,000 spent -> ₹6,000 left
        now: DateTime(2026, 12, 26),
      );
      expect(info, isNotNull);
      expect(info!.daysLeftIncludingToday, 6);
      expect(info.remainingMonthPaise, 600000);
      expect(info.safeTodayPaise, 100000); // ₹1,000/day
      expect(info.isOverBudget, isFalse);
    });

    test('handles leap year February and last day of month accurately', () {
      final leapFeb28 = BudgetCalculator.computeSafeToSpendToday(
        monthlyBudgetPaise: 200000,
        monthConfirmedPaise: 0,
        now: DateTime(2028, 2, 28), // 2028 is leap year -> 2 days left (28, 29)
      );
      expect(leapFeb28!.daysLeftIncludingToday, 2);
      expect(leapFeb28.safeTodayPaise, 100000);

      final nonLeapFeb28 = BudgetCalculator.computeSafeToSpendToday(
        monthlyBudgetPaise: 200000,
        monthConfirmedPaise: 0,
        now: DateTime(2026, 2, 28), // 1 day left
      );
      expect(nonLeapFeb28!.daysLeftIncludingToday, 1);
      expect(nonLeapFeb28.safeTodayPaise, 200000);
    });

    test('clamps safeTodayPaise to 0 when over monthly budget', () {
      final info = BudgetCalculator.computeSafeToSpendToday(
        monthlyBudgetPaise: 500000,
        monthConfirmedPaise: 625000,
        now: DateTime(2026, 12, 26),
      );
      expect(info!.safeTodayPaise, 0);
      expect(info.remainingMonthPaise, 0);
      expect(info.isOverBudget, isTrue);
      expect(info.overBudgetByPaise, 125000);
    });

    test('excludes pending UPI payments from safe-to-spend-today', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final db = DatabaseService(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      final store = SpendStore(db: db);
      await store.initialize();

      await store.updateProfile(name: 'Test', monthlyBudgetPaise: 1000000);
      final beforePending = store.safeToSpendToday!.safeTodayPaise;

      await store.upsertPendingUpiExpense(
        amountPaise: 500000,
        categoryId: 'bills',
        payeeName: 'Utility',
        upiId: 'util@okaxis',
        rawQrUri: 'upi://pay?pa=util@okaxis&pn=Utility&mc=4900',
      );

      expect(store.safeToSpendToday!.safeTodayPaise, beforePending);
      await db.close();
    });
  });
}
