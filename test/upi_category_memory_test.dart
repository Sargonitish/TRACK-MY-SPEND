import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/services/backup_service.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  group('SQLite v1 -> v2 migration', () {
    test('preserves all v1 data and backfills upi_category_map', () async {
      final tempDir = await Directory.systemTemp.createTemp('spendtrack_mig_');
      final dbPath = p.join(tempDir.path, 'legacy_v1.db');

      // 1. Create a genuine v1 database with existing categories & expenses
      final v1Db = await databaseFactoryFfiNoIsolate.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE categories (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                iconKey TEXT NOT NULL,
                colorValue INTEGER NOT NULL,
                budgetPaise INTEGER,
                sortOrder INTEGER NOT NULL DEFAULT 0
              )
            ''');
            await db.execute('''
              CREATE TABLE expenses (
                id TEXT PRIMARY KEY,
                amountPaise INTEGER NOT NULL CHECK (amountPaise > 0),
                categoryId TEXT NOT NULL,
                note TEXT,
                payeeName TEXT,
                upiId TEXT,
                method TEXT NOT NULL,
                status TEXT NOT NULL,
                dateTime INTEGER NOT NULL,
                FOREIGN KEY (categoryId) REFERENCES categories (id) ON DELETE RESTRICT
              )
            ''');
            for (final cat in DatabaseService.defaultCategories) {
              await db.insert('categories', cat.toMap());
            }
            // Older payment to shop@okaxis under Shopping
            await db.insert('expenses', <String, Object?>{
              'id': 'old_1',
              'amountPaise': 10000,
              'categoryId': 'shopping',
              'note': 'Earlier visit',
              'payeeName': 'Corner Mart',
              'upiId': 'Shop@OkAxis',
              'method': 'upi',
              'status': 'success',
              'dateTime': DateTime(2026, 12, 20, 10, 0).millisecondsSinceEpoch,
            });
            // Newer payment to same UPI ID under Food (should win backfill)
            await db.insert('expenses', <String, Object?>{
              'id': 'new_2',
              'amountPaise': 25000,
              'categoryId': 'food',
              'note': 'Snacks',
              'payeeName': 'Corner Mart',
              'upiId': 'shop@okaxis',
              'method': 'upi',
              'status': 'success',
              'dateTime': DateTime(2026, 12, 24, 18, 0).millisecondsSinceEpoch,
            });
          },
        ),
      );
      await v1Db.close();

      // 2. Reopen with current DatabaseService (v2)
      final v2Service = DatabaseService(
        factory: databaseFactoryFfiNoIsolate,
        customPath: dbPath,
      );

      final allExpenses = await v2Service.queryExpenses();
      expect(allExpenses.length, 2);
      expect(
        await v2Service.getRememberedCategoryForUpiId('SHOP@OKAXIS'),
        'food',
      );

      await v2Service.close();
      await tempDir.delete(recursive: true);
    });
  });

  group('Remember category per UPI ID + backup/restore', () {
    test('remembers, updates, reassigns on category delete, and backs up',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final db = DatabaseService(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      final store = SpendStore(db: db);
      await store.initialize();

      // Pay a UPI ID under Travel -> remembered automatically
      final exp = await store.upsertPendingUpiExpense(
        amountPaise: 8500,
        categoryId: 'travel',
        payeeName: 'Metro Rail',
        upiId: 'Metro@YBL',
        rawQrUri: 'upi://pay?pa=Metro@YBL&pn=Metro%20Rail&mc=4111',
      );
      expect(store.rememberedCategoryIdForUpi('metro@ybl'), 'travel');

      // Edit expense category to Bills -> remembered category updates too
      await store.updateExpense(exp.copyWith(categoryId: 'bills'));
      expect(store.rememberedCategoryIdForUpi('METRO@YBL'), 'bills');

      // Backup v2 includes upiCategoryMap
      final json = BackupService.encodeBackupJson(
        profile: store.profile,
        categories: store.categories,
        expenses: await store.queryExpenses(),
        upiCategoryMap: store.upiCategoryMap,
      );

      await store.clearAllData();
      expect(store.rememberedCategoryIdForUpi('metro@ybl'), isNull);

      final decoded = BackupService.decodeBackupJson(json);
      expect(decoded.version, BackupService.kBackupFormatVersion);
      expect(decoded.upiCategoryMap['metro@ybl'], 'bills');

      await store.restoreFromBackup(decoded);
      expect(store.rememberedCategoryIdForUpi('metro@ybl'), 'bills');

      // Deleting Bills category reassigns remembered UPI mapping to Other
      await store.deleteCategory('bills');
      expect(
        store.rememberedCategoryIdForUpi('metro@ybl'),
        DatabaseService.kFallbackCategoryId,
      );

      await db.close();
    });

    test('restores legacy v1 backup without upiCategoryMap cleanly', () {
      const legacyV1Json = '''
      {
        "app": "SpendTrack",
        "version": 1,
        "profile": {"name": "Old User", "monthlyBudgetPaise": 500000},
        "categories": [
          {"id": "other", "name": "Other", "iconKey": "category", "colorValue": 4279073375, "budgetPaise": null, "sortOrder": 0}
        ],
        "expenses": []
      }
      ''';
      final decoded = BackupService.decodeBackupJson(legacyV1Json);
      expect(decoded.version, 1);
      expect(decoded.upiCategoryMap, isEmpty);
    });
  });
}
