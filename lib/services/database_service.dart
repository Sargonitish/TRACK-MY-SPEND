import 'package:path/path.dart' as p;
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseService {
  DatabaseService({
    DatabaseFactory? factory,
    this.customPath,
  }) : _factory = factory ?? databaseFactory;

  static const int kDatabaseVersion = 2;
  static const String kDatabaseName = 'spendtrack.db';
  static const String kFallbackCategoryId = 'other';

  final DatabaseFactory _factory;
  final String? customPath;
  Database? _db;

  static const List<SpendCategory> defaultCategories = <SpendCategory>[
    SpendCategory(
      id: 'shopping',
      name: 'Shopping',
      iconKey: 'shopping_bag',
      colorValue: 0xFF2563EB,
      sortOrder: 0,
    ),
    SpendCategory(
      id: 'education',
      name: 'Education',
      iconKey: 'school',
      colorValue: 0xFF7C3AED,
      sortOrder: 1,
    ),
    SpendCategory(
      id: 'food',
      name: 'Food',
      iconKey: 'restaurant',
      colorValue: 0xFFD97706,
      sortOrder: 2,
    ),
    SpendCategory(
      id: 'travel',
      name: 'Travel',
      iconKey: 'directions_car',
      colorValue: 0xFF0891B2,
      sortOrder: 3,
    ),
    SpendCategory(
      id: 'bills',
      name: 'Bills',
      iconKey: 'receipt_long',
      colorValue: 0xFFDC2626,
      sortOrder: 4,
    ),
    SpendCategory(
      id: 'health',
      name: 'Health',
      iconKey: 'favorite',
      colorValue: 0xFFDB2777,
      sortOrder: 5,
    ),
    SpendCategory(
      id: 'other',
      name: 'Other',
      iconKey: 'category',
      colorValue: 0xFF0D7A5F,
      sortOrder: 6,
    ),
  ];

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;

    final String dbPath;
    if (customPath != null) {
      dbPath = customPath!;
    } else {
      final databasesPath = await _factory.getDatabasesPath();
      dbPath = p.join(databasesPath, kDatabaseName);
    }

    _db = await _factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: kDatabaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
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

    await db.execute(
      'CREATE INDEX idx_expenses_datetime ON expenses (dateTime DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_expenses_status ON expenses (status)',
    );

    await _createUpiCategoryMapTable(db);

    final batch = db.batch();
    for (final cat in defaultCategories) {
      batch.insert('categories', cat.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<void> _createUpiCategoryMapTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS upi_category_map (
        upiId TEXT PRIMARY KEY,
        categoryId TEXT NOT NULL,
        updatedAt INTEGER NOT NULL,
        FOREIGN KEY (categoryId) REFERENCES categories (id) ON DELETE CASCADE
      )
    ''');
  }

  /// Versioned migration entry point so future schema changes preserve user data.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    for (var nextVersion = oldVersion + 1;
        nextVersion <= newVersion;
        nextVersion++) {
      if (nextVersion == 2) {
        await _createUpiCategoryMapTable(db);
        // Backfill from existing expenses using the most recent expense per UPI ID.
        await db.execute('''
          INSERT OR REPLACE INTO upi_category_map (upiId, categoryId, updatedAt)
          SELECT LOWER(TRIM(e.upiId)), e.categoryId, e.dateTime
          FROM expenses e
          WHERE e.upiId IS NOT NULL AND TRIM(e.upiId) != ''
            AND e.dateTime = (
              SELECT MAX(e2.dateTime)
              FROM expenses e2
              WHERE LOWER(TRIM(e2.upiId)) = LOWER(TRIM(e.upiId))
            )
        ''');
      }
    }
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }

  // -------------------- Categories --------------------

  Future<List<SpendCategory>> getCategories() async {
    final db = await database;
    final rows = await db.query(
      'categories',
      orderBy: 'sortOrder ASC, name ASC',
    );
    return rows.map(SpendCategory.fromMap).toList();
  }

  Future<void> insertCategory(SpendCategory category) async {
    final db = await database;
    await db.insert(
      'categories',
      category.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateCategory(SpendCategory category) async {
    final db = await database;
    await db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[category.id],
    );
  }

  /// Deletes a category and reassigns its expenses to a fallback category
  /// so historical records are never lost. Refuses if only 1 category remains.
  Future<void> deleteCategory(String categoryId) async {
    final db = await database;
    final all = await getCategories();
    if (all.length <= 1) {
      throw StateError('At least one category must remain.');
    }

    final fallback = all.firstWhere(
      (c) => c.id == kFallbackCategoryId && c.id != categoryId,
      orElse: () => all.firstWhere((c) => c.id != categoryId),
    );

    await db.transaction((txn) async {
      await txn.update(
        'expenses',
        <String, Object?>{'categoryId': fallback.id},
        where: 'categoryId = ?',
        whereArgs: <Object?>[categoryId],
      );
      await txn.update(
        'upi_category_map',
        <String, Object?>{'categoryId': fallback.id},
        where: 'categoryId = ?',
        whereArgs: <Object?>[categoryId],
      );
      await txn.delete(
        'categories',
        where: 'id = ?',
        whereArgs: <Object?>[categoryId],
      );
    });
  }

  // -------------------- Expenses --------------------

  Future<void> insertExpense(Expense expense) async {
    if (expense.amountPaise <= 0) {
      throw ArgumentError('Expense amount must be greater than zero.');
    }
    final db = await database;
    await db.insert(
      'expenses',
      expense.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateExpense(Expense expense) async {
    if (expense.amountPaise <= 0) {
      throw ArgumentError('Expense amount must be greater than zero.');
    }
    final db = await database;
    await db.update(
      'expenses',
      expense.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[expense.id],
    );
  }

  Future<void> updateExpenseStatus(String id, PaymentStatus status) async {
    final db = await database;
    await db.update(
      'expenses',
      <String, Object?>{'status': status.storageValue},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> deleteExpense(String id) async {
    final db = await database;
    await db.delete(
      'expenses',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<Expense?> getExpenseById(String id) async {
    final db = await database;
    final rows = await db.query(
      'expenses',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Expense.fromMap(rows.first);
  }

  Future<List<Expense>> getRecentExpenses({int limit = 5}) async {
    final db = await database;
    final rows = await db.query(
      'expenses',
      orderBy: 'dateTime DESC',
      limit: limit,
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<List<Expense>> getPendingExpenses() async {
    final db = await database;
    final rows = await db.query(
      'expenses',
      where: 'status = ?',
      whereArgs: <Object?>[PaymentStatus.pending.storageValue],
      orderBy: 'dateTime DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  /// Queries expenses with optional search text, category filter, and
  /// [startInclusive, endExclusive) date window.
  Future<List<Expense>> queryExpenses({
    String? searchQuery,
    String? categoryId,
    DateTime? startInclusive,
    DateTime? endExclusive,
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (categoryId != null && categoryId.isNotEmpty) {
      whereClauses.add('e.categoryId = ?');
      whereArgs.add(categoryId);
    }

    if (startInclusive != null) {
      whereClauses.add('e.dateTime >= ?');
      whereArgs.add(startInclusive.millisecondsSinceEpoch);
    }

    if (endExclusive != null) {
      whereClauses.add('e.dateTime < ?');
      whereArgs.add(endExclusive.millisecondsSinceEpoch);
    }

    final trimmed = searchQuery?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      final like = '%${trimmed.toLowerCase()}%';
      whereClauses.add(
        '(LOWER(COALESCE(e.note, \'\')) LIKE ? '
        'OR LOWER(COALESCE(e.payeeName, \'\')) LIKE ? '
        'OR LOWER(COALESCE(e.upiId, \'\')) LIKE ? '
        'OR LOWER(COALESCE(c.name, \'\')) LIKE ?)',
      );
      whereArgs.addAll(<Object?>[like, like, like, like]);
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';

    final rows = await db.rawQuery(
      '''
      SELECT e.*
      FROM expenses e
      LEFT JOIN categories c ON c.id = e.categoryId
      $whereSql
      ORDER BY e.dateTime DESC
      ''',
      whereArgs,
    );
    return rows.map(Expense.fromMap).toList();
  }

  /// Sums only confirmed (`success`) expenses in [startInclusive, endExclusive).
  Future<int> getConfirmedTotalPaiseBetween(
    DateTime startInclusive,
    DateTime endExclusive,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amountPaise), 0) AS total
      FROM expenses
      WHERE status = ? AND dateTime >= ? AND dateTime < ?
      ''',
      <Object?>[
        PaymentStatus.success.storageValue,
        startInclusive.millisecondsSinceEpoch,
        endExclusive.millisecondsSinceEpoch,
      ],
    );
    final value = rows.first['total'];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }

  /// Returns confirmed (`success`) spend per categoryId in [startInclusive, endExclusive).
  Future<Map<String, int>> getConfirmedCategoryTotalsBetween(
    DateTime startInclusive,
    DateTime endExclusive,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT categoryId, COALESCE(SUM(amountPaise), 0) AS total
      FROM expenses
      WHERE status = ? AND dateTime >= ? AND dateTime < ?
      GROUP BY categoryId
      ''',
      <Object?>[
        PaymentStatus.success.storageValue,
        startInclusive.millisecondsSinceEpoch,
        endExclusive.millisecondsSinceEpoch,
      ],
    );
    final result = <String, int>{};
    for (final row in rows) {
      final catId = row['categoryId'] as String?;
      final total = row['total'];
      if (catId != null && total is num) {
        result[catId] = total.toInt();
      }
    }
    return result;
  }

  // -------------------- UPI Category Memory --------------------

  static String normalizeUpiId(String upiId) => upiId.trim().toLowerCase();

  Future<void> rememberCategoryForUpiId(
    String upiId,
    String categoryId,
  ) async {
    final normalized = normalizeUpiId(upiId);
    if (normalized.isEmpty) return;
    final db = await database;
    await db.insert(
      'upi_category_map',
      <String, Object?>{
        'upiId': normalized,
        'categoryId': categoryId,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getRememberedCategoryForUpiId(String upiId) async {
    final normalized = normalizeUpiId(upiId);
    if (normalized.isEmpty) return null;
    final db = await database;
    final rows = await db.query(
      'upi_category_map',
      columns: <String>['categoryId'],
      where: 'upiId = ?',
      whereArgs: <Object?>[normalized],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['categoryId'] as String?;
  }

  Future<Map<String, String>> getAllUpiCategoryMappings() async {
    final db = await database;
    final rows = await db.query('upi_category_map');
    final result = <String, String>{};
    for (final row in rows) {
      final upiId = row['upiId'] as String?;
      final categoryId = row['categoryId'] as String?;
      if (upiId != null && categoryId != null) {
        result[upiId] = categoryId;
      }
    }
    return result;
  }

  /// Atomically replaces all categories, expenses, and UPI category mappings
  /// (used for backup restore).
  Future<void> replaceAllData({
    required List<SpendCategory> categories,
    required List<Expense> expenses,
    Map<String, String> upiCategoryMap = const <String, String>{},
  }) async {
    if (categories.isEmpty) {
      throw ArgumentError('At least one category is required.');
    }
    final db = await database;
    final validCatIds = categories.map((c) => c.id).toSet();
    final fallbackId = validCatIds.contains(kFallbackCategoryId)
        ? kFallbackCategoryId
        : categories.first.id;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      await txn.delete('upi_category_map');
      await txn.delete('expenses');
      await txn.delete('categories');

      for (final cat in categories) {
        await txn.insert('categories', cat.toMap());
      }
      for (final exp in expenses) {
        if (exp.amountPaise <= 0) continue;
        final safeExp = validCatIds.contains(exp.categoryId)
            ? exp
            : exp.copyWith(categoryId: fallbackId);
        await txn.insert('expenses', safeExp.toMap());
      }
      for (final entry in upiCategoryMap.entries) {
        final normalized = normalizeUpiId(entry.key);
        if (normalized.isEmpty) continue;
        final safeCat =
            validCatIds.contains(entry.value) ? entry.value : fallbackId;
        await txn.insert(
          'upi_category_map',
          <String, Object?>{
            'upiId': normalized,
            'categoryId': safeCat,
            'updatedAt': nowMs,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  /// Atomically clears all expenses, UPI mappings, and resets categories back
  /// to the 7 defaults.
  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('upi_category_map');
      await txn.delete('expenses');
      await txn.delete('categories');
      for (final cat in defaultCategories) {
        await txn.insert('categories', cat.toMap());
      }
    });
  }
}
