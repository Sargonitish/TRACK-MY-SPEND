import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendtrack/models/user_profile.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/services/backup_service.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  group('Budget alerts (80% and 100%)', () {
    test('triggers 80% warning and 100% exceeded for monthly and category budgets',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final db = DatabaseService(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      final store = SpendStore(db: db);
      await store.initialize();

      // Monthly budget ₹1,000 (100000 paise), Food budget ₹500 (50000 paise)
      await store.updateProfile(name: 'Aarav', monthlyBudgetPaise: 100000);
      await store.setCategoryBudget('food', 50000);

      // Spend ₹400 on Food (80% of Food, 40% of Monthly)
      await store.addCashExpense(amountPaise: 40000, categoryId: 'food');
      expect(store.activeBudgetAlerts.length, 1);
      expect(store.activeBudgetAlerts.first.label, 'Food');
      expect(store.activeBudgetAlerts.first.level, BudgetAlertLevel.warning80);

      // Pending ₹500 UPI must NOT trigger monthly alert
      await store.upsertPendingUpiExpense(
        amountPaise: 50000,
        categoryId: 'shopping',
        payeeName: 'Shop',
        upiId: 'shop@okaxis',
        rawQrUri: 'upi://pay?pa=shop@okaxis&pn=Shop&mc=5411',
      );
      expect(store.activeBudgetAlerts.length, 1);

      // Add confirmed ₹450 on Travel -> Monthly ₹850 (85% warning)
      await store.addCashExpense(amountPaise: 45000, categoryId: 'travel');
      expect(store.activeBudgetAlerts.length, 2);
      expect(
        store.activeBudgetAlerts
            .firstWhere((a) => a.label == 'Monthly')
            .level,
        BudgetAlertLevel.warning80,
      );

      // Add confirmed ₹200 on Food -> Food ₹600 (120%), Monthly ₹1,050 (105%)
      await store.addCashExpense(amountPaise: 20000, categoryId: 'food');
      expect(
        store.activeBudgetAlerts
            .firstWhere((a) => a.label == 'Monthly')
            .level,
        BudgetAlertLevel.exceeded100,
      );
      expect(
        store.activeBudgetAlerts.firstWhere((a) => a.label == 'Food').level,
        BudgetAlertLevel.exceeded100,
      );

      await db.close();
    });
  });

  group('Backup, restore, and clear all data', () {
    test('round-trips profile, categories, and expenses through JSON backup',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final db = DatabaseService(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      final store = SpendStore(db: db);
      await store.initialize();

      await store.updateProfile(name: 'Priya', monthlyBudgetPaise: 200000);
      await store.addCategory(
        name: 'Coffee',
        iconKey: 'local_cafe',
        colorValue: 0xFFD97706,
      );
      final coffeeCat =
          store.categories.firstWhere((c) => c.name == 'Coffee');
      await store.addCashExpense(
        amountPaise: 18500,
        categoryId: coffeeCat.id,
        note: 'Cold brew',
      );

      final allExpenses = await store.queryExpenses();
      final json = BackupService.encodeBackupJson(
        profile: store.profile,
        categories: store.categories,
        expenses: allExpenses,
      );

      // Clear all data
      await store.clearAllData();
      expect(store.profile.name, isEmpty);
      expect(store.profile.monthlyBudgetPaise, isNull);
      expect(store.categories.length, 7);
      expect(await store.queryExpenses(), isEmpty);

      // Restore from JSON
      final decoded = BackupService.decodeBackupJson(json);
      await store.restoreFromBackup(decoded);

      expect(store.profile.name, 'Priya');
      expect(store.profile.monthlyBudgetPaise, 200000);
      expect(store.categories.any((c) => c.name == 'Coffee'), isTrue);
      final restoredExpenses = await store.queryExpenses();
      expect(restoredExpenses.length, 1);
      expect(restoredExpenses.first.amountPaise, 18500);
      expect(restoredExpenses.first.note, 'Cold brew');

      await db.close();
    });

    test('rejects invalid backup JSON cleanly', () {
      expect(
        () => BackupService.decodeBackupJson('not json'),
        throwsA(isA<BackupException>()),
      );
      expect(
        () => BackupService.decodeBackupJson('{"version": 1}'),
        throwsA(isA<BackupException>()),
      );
    });
  });
}
