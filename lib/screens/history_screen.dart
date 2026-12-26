import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/screens/add_expense_screen.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/theme/app_tokens.dart';
import 'package:spendtrack/widgets/empty_state.dart';
import 'package:spendtrack/widgets/expense_tile.dart';

enum _DatePreset { all, today, thisWeek, thisMonth, custom }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedCategoryId;
  _DatePreset _datePreset = _DatePreset.all;
  DateTimeRange? _customRange;
  List<Expense> _expenses = <Expense>[];
  bool _isLoading = true;
  SpendStore? _observedStore;

  static final DateFormat _shortDate = DateFormat('d MMM');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = context.read<SpendStore>();
    if (_observedStore != store) {
      _observedStore?.removeListener(_onStoreChanged);
      _observedStore = store;
      _observedStore!.addListener(_onStoreChanged);
      _loadFiltered();
    }
  }

  @override
  void dispose() {
    _observedStore?.removeListener(_onStoreChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    if (!mounted) return;
    _loadFiltered();
  }

  (DateTime?, DateTime?) _resolveDateBounds() {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    return switch (_datePreset) {
      _DatePreset.all => (null, null),
      _DatePreset.today => (
          startOfToday,
          startOfToday.add(const Duration(days: 1)),
        ),
      _DatePreset.thisWeek => (
          startOfToday.subtract(Duration(days: now.weekday - DateTime.monday)),
          startOfToday
              .subtract(Duration(days: now.weekday - DateTime.monday))
              .add(const Duration(days: 7)),
        ),
      _DatePreset.thisMonth => (
          DateTime(now.year, now.month, 1),
          DateTime(now.year, now.month + 1, 1),
        ),
      _DatePreset.custom => _customRange == null
          ? (null, null)
          : (
              DateTime(
                _customRange!.start.year,
                _customRange!.start.month,
                _customRange!.start.day,
              ),
              DateTime(
                _customRange!.end.year,
                _customRange!.end.month,
                _customRange!.end.day,
              ).add(const Duration(days: 1)),
            ),
    };
  }

  Future<void> _loadFiltered() async {
    final store = _observedStore;
    if (store == null) return;
    final (start, end) = _resolveDateBounds();
    final rows = await store.queryExpenses(
      searchQuery: _searchQuery,
      categoryId: _selectedCategoryId,
      startInclusive: start,
      endExclusive: end,
    );
    if (!mounted) return;
    setState(() {
      _expenses = rows;
      _isLoading = false;
    });
  }

  bool get _hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategoryId != null ||
      _datePreset != _DatePreset.all;

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedCategoryId = null;
      _datePreset = _DatePreset.all;
      _customRange = null;
    });
    _loadFiltered();
  }

  Future<void> _pickDateFilter() async {
    final choice = await showModalBottomSheet<_DatePreset>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.all_inclusive),
                  title: const Text('All dates'),
                  selected: _datePreset == _DatePreset.all,
                  onTap: () => Navigator.of(sheetContext).pop(_DatePreset.all),
                ),
                ListTile(
                  leading: const Icon(Icons.today_outlined),
                  title: const Text('Today'),
                  selected: _datePreset == _DatePreset.today,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_DatePreset.today),
                ),
                ListTile(
                  leading: const Icon(Icons.view_week_outlined),
                  title: const Text('This week (Mon to Sun)'),
                  selected: _datePreset == _DatePreset.thisWeek,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_DatePreset.thisWeek),
                ),
                ListTile(
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: const Text('This month'),
                  selected: _datePreset == _DatePreset.thisMonth,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_DatePreset.thisMonth),
                ),
                ListTile(
                  leading: const Icon(Icons.date_range_outlined),
                  title: const Text('Custom date range'),
                  selected: _datePreset == _DatePreset.custom,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_DatePreset.custom),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (choice == null || !mounted) return;

    if (choice == _DatePreset.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 5),
        lastDate: now,
        initialDateRange: _customRange,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _datePreset = _DatePreset.custom;
        _customRange = picked;
      });
    } else {
      setState(() {
        _datePreset = choice;
        _customRange = null;
      });
    }
    await _loadFiltered();
  }

  String _dateChipLabel() {
    return switch (_datePreset) {
      _DatePreset.all => 'All dates',
      _DatePreset.today => 'Today',
      _DatePreset.thisWeek => 'This week',
      _DatePreset.thisMonth => 'This month',
      _DatePreset.custom => _customRange == null
          ? 'Custom'
          : '${_shortDate.format(_customRange!.start)} - ${_shortDate.format(_customRange!.end)}',
    };
  }

  Future<void> _openEdit(Expense expense) async {
    final result = await Navigator.of(context).push<ExpenseFormResult>(
      MaterialPageRoute<ExpenseFormResult>(
        builder: (_) => AddExpenseScreen(existingExpense: expense),
      ),
    );
    if (!mounted) return;
    if (result?.deletedExpense != null) {
      _showUndoDeleteSnackBar(result!.deletedExpense!);
    }
    await _loadFiltered();
  }

  Future<void> _deleteWithUndo(Expense expense) async {
    final store = context.read<SpendStore>();
    await store.deleteExpense(expense.id);
    if (!mounted) return;
    _showUndoDeleteSnackBar(expense);
  }

  void _showUndoDeleteSnackBar(Expense deleted) {
    final store = context.read<SpendStore>();
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Deleted ${CurrencyFormatter.formatPaise(deleted.amountPaise)}',
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            store.restoreExpense(deleted);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final store = context.watch<SpendStore>();

    final confirmedSumPaise = _expenses
        .where((e) => e.status == PaymentStatus.success)
        .fold<int>(0, (sum, e) => sum + e.amountPaise);

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: <Widget>[
          if (_hasActiveFilters)
            TextButton(
              onPressed: _clearFilters,
              child: const Text('Reset'),
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // Search input
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search note, payee, UPI ID, or category',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                          _loadFiltered();
                        },
                        icon: const Icon(Icons.close, size: 18),
                      ),
              ),
              onChanged: (value) {
                setState(() => _searchQuery = value);
                _loadFiltered();
              },
            ),
          ),

          // Date + Category filter chips
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              children: <Widget>[
                FilterChip(
                  selected: _datePreset != _DatePreset.all,
                  showCheckmark: false,
                  avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text(_dateChipLabel()),
                  onSelected: (_) => _pickDateFilter(),
                ),
                const SizedBox(width: AppSpacing.sm),
                ChoiceChip(
                  selected: _selectedCategoryId == null,
                  showCheckmark: false,
                  label: const Text('All'),
                  onSelected: (_) {
                    setState(() => _selectedCategoryId = null);
                    _loadFiltered();
                  },
                ),
                for (final cat in store.categories) ...<Widget>[
                  const SizedBox(width: AppSpacing.sm),
                  ChoiceChip(
                    selected: _selectedCategoryId == cat.id,
                    showCheckmark: false,
                    avatar: Icon(
                      cat.icon,
                      size: 16,
                      color: _selectedCategoryId == cat.id
                          ? theme.colorScheme.onPrimaryContainer
                          : cat.color,
                    ),
                    label: Text(cat.name),
                    onSelected: (_) {
                      setState(() {
                        _selectedCategoryId =
                            _selectedCategoryId == cat.id ? null : cat.id;
                      });
                      _loadFiltered();
                    },
                  ),
                ],
              ],
            ),
          ),

          // Filtered count & confirmed total summary bar
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Text(
                  '${_expenses.length} ${_expenses.length == 1 ? 'expense' : 'expenses'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  'Confirmed: ${CurrencyFormatter.formatPaise(confirmedSumPaise)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),

          // Expense list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _expenses.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Center(
                          child: _hasActiveFilters
                              ? EmptyState(
                                  icon: Icons.filter_list_off,
                                  title: 'No matching expenses',
                                  subtitle:
                                      'Try clearing your search text or changing the category and date filters.',
                                  actionLabel: 'Clear filters',
                                  onAction: _clearFilters,
                                )
                              : const EmptyState(
                                  icon: Icons.history,
                                  title: 'No history yet',
                                  subtitle:
                                      'Expenses you add on Home will appear here for searching, editing, or deleting.',
                                ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadFiltered,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.xs,
                            AppSpacing.lg,
                            AppSpacing.xxl,
                          ),
                          itemCount: _expenses.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final expense = _expenses[index];
                            return Dismissible(
                              key: ValueKey<String>(expense.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(
                                  right: AppSpacing.xl,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.dangerBg,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                  border: Border.all(color: colors.danger),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.delete_outline,
                                      color: colors.danger,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Text(
                                      'Delete',
                                      style: TextStyle(
                                        color: colors.danger,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              onDismissed: (_) => _deleteWithUndo(expense),
                              child: ExpenseTile(
                                expense: expense,
                                category:
                                    store.categoryById(expense.categoryId),
                                onTap: () => _openEdit(expense),
                                onMarkSuccess:
                                    expense.status == PaymentStatus.pending
                                        ? () => store.updateExpenseStatus(
                                              expense.id,
                                              PaymentStatus.success,
                                            )
                                        : null,
                                onMarkFailed:
                                    expense.status == PaymentStatus.pending
                                        ? () => store.updateExpenseStatus(
                                              expense.id,
                                              PaymentStatus.failed,
                                            )
                                        : null,
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
