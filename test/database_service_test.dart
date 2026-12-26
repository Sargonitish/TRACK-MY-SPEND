import 'package:flutter_test/flutter_test.dart';
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late DatabaseService db;

  setUp(() {
    db = DatabaseService(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds 7 default categories on creation', () async {
    final categories = await db.getCategories();
    expect(categories.length, 7);
    expect(
      categories.map((c) => c.name).toList(),
      <String>[
        'Shopping',
        'Education',
        'Food',
        'Travel',
        'Bills',
        'Health',
        'Other',
      ],
    );
  });

  test('stores amounts as integer paise and counts only confirmed expenses',
      () async {
    final now = DateTime(2026, 12, 25, 10, 30);
    final start = DateTime(2026, 12, 25);
    final end = DateTime(2026, 12, 26);

    await db.insertExpense(
      Expense(
        id: 'e1',
        amountPaise: 15050,
        categoryId: 'food',
        note: 'Lunch',
        method: PaymentMethod.cash,
        status: PaymentStatus.success,
        dateTime: now,
      ),
    );
    await db.insertExpense(
      Expense(
        id: 'e2',
        amountPaise: 50000,
        categoryId: 'shopping',
        note: 'Pending UPI',
        method: PaymentMethod.upi,
        status: PaymentStatus.pending,
        dateTime: now.add(const Duration(minutes: 5)),
      ),
    );
    await db.insertExpense(
      Expense(
        id: 'e3',
        amountPaise: 20000,
        categoryId: 'bills',
        note: 'Failed UPI',
        method: PaymentMethod.upi,
        status: PaymentStatus.failed,
        dateTime: now.add(const Duration(minutes: 10)),
      ),
    );

    final total = await db.getConfirmedTotalPaiseBetween(start, end);
    expect(total, 15050);

    final pending = await db.getPendingExpenses();
    expect(pending.length, 1);
    expect(pending.first.id, 'e2');

    // Updating the pending record to success updates totals without duplicating
    await db.updateExpenseStatus('e2', PaymentStatus.success);
    final updatedTotal = await db.getConfirmedTotalPaiseBetween(start, end);
    expect(updatedTotal, 65050);
    expect(await db.getPendingExpenses(), isEmpty);
  });

  test('rejects zero or negative expense amounts', () async {
    await expectLater(
      db.insertExpense(
        Expense(
          id: 'bad',
          amountPaise: 0,
          categoryId: 'food',
          method: PaymentMethod.cash,
          status: PaymentStatus.success,
          dateTime: DateTime.now(),
        ),
      ),
      throwsArgumentError,
    );
  });

  test('deleting a category reassigns its expenses to Other', () async {
    await db.insertCategory(
      const SpendCategory(
        id: 'coffee',
        name: 'Coffee',
        iconKey: 'local_cafe',
        colorValue: 0xFFD97706,
        sortOrder: 7,
      ),
    );

    await db.insertExpense(
      Expense(
        id: 'e_coffee',
        amountPaise: 12000,
        categoryId: 'coffee',
        method: PaymentMethod.cash,
        status: PaymentStatus.success,
        dateTime: DateTime.now(),
      ),
    );

    await db.deleteCategory('coffee');

    final moved = await db.getExpenseById('e_coffee');
    expect(moved, isNotNull);
    expect(moved!.categoryId, DatabaseService.kFallbackCategoryId);
  });

  test('queries expenses by search text, category, and date range', () async {
    await db.insertExpense(
      Expense(
        id: 'q1',
        amountPaise: 25000,
        categoryId: 'food',
        note: 'Filter coffee',
        payeeName: 'Udupi Cafe',
        upiId: 'udupi@okaxis',
        method: PaymentMethod.upi,
        status: PaymentStatus.success,
        dateTime: DateTime(2026, 12, 20, 9, 0),
      ),
    );
    await db.insertExpense(
      Expense(
        id: 'q2',
        amountPaise: 120000,
        categoryId: 'travel',
        note: 'Airport cab',
        method: PaymentMethod.cash,
        status: PaymentStatus.success,
        dateTime: DateTime(2026, 12, 25, 14, 0),
      ),
    );

    final bySearchNote = await db.queryExpenses(searchQuery: 'coffee');
    expect(bySearchNote.map((e) => e.id).toList(), <String>['q1']);

    final bySearchUpi = await db.queryExpenses(searchQuery: 'okaxis');
    expect(bySearchUpi.map((e) => e.id).toList(), <String>['q1']);

    final byCategory = await db.queryExpenses(categoryId: 'travel');
    expect(byCategory.map((e) => e.id).toList(), <String>['q2']);

    final byDate = await db.queryExpenses(
      startInclusive: DateTime(2026, 12, 24),
      endExclusive: DateTime(2026, 12, 26),
    );
    expect(byDate.map((e) => e.id).toList(), <String>['q2']);
  });
}
