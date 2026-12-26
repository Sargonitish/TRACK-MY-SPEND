import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/models/user_profile.dart';
import 'package:spendtrack/services/backup_service.dart';
import 'package:spendtrack/services/budget_calculator.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:spendtrack/services/update_service.dart';

class SpendStore extends ChangeNotifier {
  SpendStore({required DatabaseService db}) : _database = db;

  static const String _kThemeModeKey = 'spendtrack_theme_mode';
  static const String _kActivePendingExpenseIdKey =
      'spendtrack_active_pending_expense_id';
  static const String _kActivePendingQrUriKey =
      'spendtrack_active_pending_qr_uri';
  static const String _kUserNameKey = 'spendtrack_user_name';
  static const String _kMonthlyBudgetPaiseKey =
      'spendtrack_monthly_budget_paise';

  final DatabaseService _database;

  List<SpendCategory> _categories = <SpendCategory>[];
  List<Expense> _recentExpenses = <Expense>[];
  List<Expense> _pendingExpenses = <Expense>[];
  Map<String, int> _monthCategoryTotalsPaise = <String, int>{};
  Map<String, String> _upiCategoryMap = <String, String>{};
  int _todayTotalPaise = 0;
  int _weekTotalPaise = 0;
  int _monthTotalPaise = 0;
  UserProfile _profile = const UserProfile();
  ThemeMode _themeMode = ThemeMode.system;
  bool _isLoading = true;
  String? _activePendingExpenseId;
  String? _activePendingQrUri;
  AppUpdateInfo? _availableUpdate;
  String _installedVersionLabel = 'v1.0.0';

  List<SpendCategory> get categories => List.unmodifiable(_categories);
  List<Expense> get recentExpenses => List.unmodifiable(_recentExpenses);
  List<Expense> get pendingExpenses => List.unmodifiable(_pendingExpenses);
  Map<String, int> get monthCategoryTotalsPaise =>
      Map.unmodifiable(_monthCategoryTotalsPaise);
  Map<String, String> get upiCategoryMap => Map.unmodifiable(_upiCategoryMap);

  String? rememberedCategoryIdForUpi(String upiId) {
    final normalized = DatabaseService.normalizeUpiId(upiId);
    final catId = _upiCategoryMap[normalized];
    if (catId == null) return null;
    return categoryById(catId) != null ? catId : null;
  }
  int get todayTotalPaise => _todayTotalPaise;
  int get weekTotalPaise => _weekTotalPaise;
  int get monthTotalPaise => _monthTotalPaise;
  UserProfile get profile => _profile;
  ThemeMode get themeMode => _themeMode;
  bool get isLoading => _isLoading;
  String? get activePendingExpenseId => _activePendingExpenseId;
  String? get activePendingQrUri => _activePendingQrUri;
  AppUpdateInfo? get availableUpdate => _availableUpdate;
  String get installedVersionLabel => _installedVersionLabel;

  SafeToSpendInfo? get safeToSpendToday =>
      BudgetCalculator.computeSafeToSpendToday(
        monthlyBudgetPaise: _profile.monthlyBudgetPaise,
        monthConfirmedPaise: _monthTotalPaise,
        now: DateTime.now(),
      );

  /// Active budget alerts (80% warning and 100% exceeded) for the current month.
  List<BudgetAlert> get activeBudgetAlerts {
    final alerts = <BudgetAlert>[];
    if (_profile.hasMonthlyBudget) {
      final budget = _profile.monthlyBudgetPaise!;
      final ratio = _monthTotalPaise / budget;
      if (ratio >= 1.0) {
        alerts.add(
          BudgetAlert(
            label: 'Monthly',
            spentPaise: _monthTotalPaise,
            budgetPaise: budget,
            level: BudgetAlertLevel.exceeded100,
          ),
        );
      } else if (ratio >= 0.8) {
        alerts.add(
          BudgetAlert(
            label: 'Monthly',
            spentPaise: _monthTotalPaise,
            budgetPaise: budget,
            level: BudgetAlertLevel.warning80,
          ),
        );
      }
    }

    for (final cat in _categories) {
      final budget = cat.budgetPaise;
      if (budget == null || budget <= 0) continue;
      final spent = _monthCategoryTotalsPaise[cat.id] ?? 0;
      final ratio = spent / budget;
      if (ratio >= 1.0) {
        alerts.add(
          BudgetAlert(
            label: cat.name,
            spentPaise: spent,
            budgetPaise: budget,
            level: BudgetAlertLevel.exceeded100,
          ),
        );
      } else if (ratio >= 0.8) {
        alerts.add(
          BudgetAlert(
            label: cat.name,
            spentPaise: spent,
            budgetPaise: budget,
            level: BudgetAlertLevel.warning80,
          ),
        );
      }
    }

    return alerts;
  }

  SpendCategory? categoryById(String id) {
    for (final cat in _categories) {
      if (cat.id == id) return cat;
    }
    return null;
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    final savedTheme = prefs.getString(_kThemeModeKey);
    _themeMode = switch (savedTheme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _activePendingExpenseId = prefs.getString(_kActivePendingExpenseIdKey);
    _activePendingQrUri = prefs.getString(_kActivePendingQrUriKey);
    _profile = UserProfile(
      name: prefs.getString(_kUserNameKey) ?? '',
      monthlyBudgetPaise: prefs.getInt(_kMonthlyBudgetPaiseKey),
    );
    _installedVersionLabel = await UpdateService.getInstalledVersionLabel();

    await refresh();
  }

  Future<void> refresh() async {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final startOfTomorrow = startOfToday.add(const Duration(days: 1));

    // Week is Monday 00:00 to next Monday 00:00
    final daysSinceMonday = now.weekday - DateTime.monday;
    final startOfWeek = startOfToday.subtract(Duration(days: daysSinceMonday));
    final startOfNextWeek = startOfWeek.add(const Duration(days: 7));

    final startOfMonth = DateTime(now.year, now.month, 1);
    final startOfNextMonth = DateTime(now.year, now.month + 1, 1);

    final results = await Future.wait<Object>(<Future<Object>>[
      _database.getCategories(),
      _database.getRecentExpenses(limit: 5),
      _database.getPendingExpenses(),
      _database.getConfirmedTotalPaiseBetween(startOfToday, startOfTomorrow),
      _database.getConfirmedTotalPaiseBetween(startOfWeek, startOfNextWeek),
      _database.getConfirmedTotalPaiseBetween(startOfMonth, startOfNextMonth),
      _database.getConfirmedCategoryTotalsBetween(startOfMonth, startOfNextMonth),
      _database.getAllUpiCategoryMappings(),
    ]);

    _categories = results[0] as List<SpendCategory>;
    _recentExpenses = results[1] as List<Expense>;
    _pendingExpenses = results[2] as List<Expense>;
    _todayTotalPaise = results[3] as int;
    _weekTotalPaise = results[4] as int;
    _monthTotalPaise = results[5] as int;
    _monthCategoryTotalsPaise = results[6] as Map<String, int>;
    _upiCategoryMap = results[7] as Map<String, String>;
    _isLoading = false;
    notifyListeners();
  }

  Future<AppUpdateInfo?> checkForUpdates() async {
    final update = await UpdateService.checkForUpdate();
    _availableUpdate = update;
    notifyListeners();
    return update;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeModeKey, mode.name);
  }

  Future<void> updateProfile({
    required String name,
    int? monthlyBudgetPaise,
  }) async {
    final trimmed = name.trim();
    final validBudget =
        (monthlyBudgetPaise != null && monthlyBudgetPaise > 0)
            ? monthlyBudgetPaise
            : null;
    _profile = UserProfile(
      name: trimmed,
      monthlyBudgetPaise: validBudget,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kUserNameKey, trimmed);
    if (validBudget != null) {
      await prefs.setInt(_kMonthlyBudgetPaiseKey, validBudget);
    } else {
      await prefs.remove(_kMonthlyBudgetPaiseKey);
    }
    notifyListeners();
  }

  Future<void> setCategoryBudget(String categoryId, int? budgetPaise) async {
    final cat = categoryById(categoryId);
    if (cat == null) return;
    final valid = (budgetPaise != null && budgetPaise > 0) ? budgetPaise : null;
    await _database.updateCategory(
      cat.copyWith(budgetPaise: valid, clearBudget: valid == null),
    );
    await refresh();
  }

  Future<void> restoreFromBackup(SpendTrackBackup backup) async {
    await _database.replaceAllData(
      categories: backup.categories,
      expenses: backup.expenses,
      upiCategoryMap: backup.upiCategoryMap,
    );
    await updateProfile(
      name: backup.profile.name,
      monthlyBudgetPaise: backup.profile.monthlyBudgetPaise,
    );
    await clearActivePendingPrompt();
    await refresh();
  }

  Future<void> clearAllData() async {
    await _database.clearAllData();
    await updateProfile(name: '', monthlyBudgetPaise: null);
    await clearActivePendingPrompt();
    await refresh();
  }

  // -------------------- Category Actions --------------------

  Future<void> addCategory({
    required String name,
    required String iconKey,
    required int colorValue,
    int? budgetPaise,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }
    final nextOrder = _categories.isEmpty
        ? 0
        : _categories.map((c) => c.sortOrder).reduce((a, b) => a > b ? a : b) +
            1;
    final category = SpendCategory(
      id: 'cat_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
      iconKey: iconKey,
      colorValue: colorValue,
      budgetPaise: budgetPaise,
      sortOrder: nextOrder,
    );
    await _database.insertCategory(category);
    await refresh();
  }

  Future<void> updateCategory(SpendCategory updated) async {
    final trimmed = updated.name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }
    await _database.updateCategory(updated.copyWith(name: trimmed));
    await refresh();
  }

  Future<void> deleteCategory(String categoryId) async {
    await _database.deleteCategory(categoryId);
    await refresh();
  }

  // -------------------- Expense Actions --------------------

  Future<Expense> addCashExpense({
    required int amountPaise,
    required String categoryId,
    String? note,
    DateTime? dateTime,
  }) async {
    final cleanNote = note?.trim();
    final expense = Expense(
      id: 'exp_${DateTime.now().microsecondsSinceEpoch}',
      amountPaise: amountPaise,
      categoryId: categoryId,
      note: (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote,
      method: PaymentMethod.cash,
      status: PaymentStatus.success,
      dateTime: dateTime ?? DateTime.now(),
    );
    await _database.insertExpense(expense);
    await refresh();
    return expense;
  }

  /// Creates a single pending UPI expense, or updates the existing pending
  /// record on fallback/retry so no duplicate expense is ever created.
  Future<Expense> upsertPendingUpiExpense({
    String? existingExpenseId,
    required int amountPaise,
    required String categoryId,
    required String payeeName,
    required String upiId,
    required String rawQrUri,
    String? note,
    DateTime? dateTime,
  }) async {
    final cleanNote = note?.trim();
    final id = existingExpenseId ?? 'exp_${DateTime.now().microsecondsSinceEpoch}';
    final existing =
        existingExpenseId != null ? await _database.getExpenseById(id) : null;

    final expense = Expense(
      id: id,
      amountPaise: amountPaise,
      categoryId: categoryId,
      note: (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote,
      payeeName: payeeName,
      upiId: upiId,
      method: PaymentMethod.upi,
      status: PaymentStatus.pending,
      dateTime: existing?.dateTime ?? dateTime ?? DateTime.now(),
    );

    if (existing != null) {
      await _database.updateExpense(expense);
    } else {
      await _database.insertExpense(expense);
    }
    await _database.rememberCategoryForUpiId(upiId, categoryId);

    _activePendingExpenseId = expense.id;
    _activePendingQrUri = rawQrUri;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActivePendingExpenseIdKey, expense.id);
    await prefs.setString(_kActivePendingQrUriKey, rawQrUri);

    await refresh();
    return expense;
  }

  Future<void> clearActivePendingPrompt() async {
    _activePendingExpenseId = null;
    _activePendingQrUri = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kActivePendingExpenseIdKey);
    await prefs.remove(_kActivePendingQrUriKey);
    notifyListeners();
  }

  Future<Expense?> getExpenseById(String id) {
    return _database.getExpenseById(id);
  }

  Future<void> updateExpense(Expense expense) async {
    await _database.updateExpense(expense);
    if (expense.upiId != null && expense.upiId!.trim().isNotEmpty) {
      await _database.rememberCategoryForUpiId(
        expense.upiId!,
        expense.categoryId,
      );
    }
    await refresh();
  }

  Future<void> updateExpenseStatus(String expenseId, PaymentStatus status) async {
    await _database.updateExpenseStatus(expenseId, status);
    await refresh();
  }

  Future<void> deleteExpense(String expenseId) async {
    await _database.deleteExpense(expenseId);
    await refresh();
  }

  Future<void> restoreExpense(Expense expense) async {
    await _database.insertExpense(expense);
    await refresh();
  }

  Future<List<Expense>> queryExpenses({
    String? searchQuery,
    String? categoryId,
    DateTime? startInclusive,
    DateTime? endExclusive,
  }) {
    return _database.queryExpenses(
      searchQuery: searchQuery,
      categoryId: categoryId,
      startInclusive: startInclusive,
      endExclusive: endExclusive,
    );
  }
}
