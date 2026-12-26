import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/screens/add_expense_screen.dart';
import 'package:spendtrack/screens/scan_pay_screen.dart';
import 'package:spendtrack/services/budget_calculator.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/theme/app_tokens.dart';
import 'package:spendtrack/widgets/budget_banner.dart';
import 'package:spendtrack/widgets/category_sheet.dart';
import 'package:spendtrack/widgets/empty_state.dart';
import 'package:spendtrack/widgets/expense_tile.dart';
import 'package:spendtrack/widgets/update_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isEditingCategories = false;

  Future<void> _openAddExpense({String? categoryId}) async {
    await Navigator.of(context).push<ExpenseFormResult>(
      MaterialPageRoute<ExpenseFormResult>(
        builder: (_) => AddExpenseScreen(initialCategoryId: categoryId),
      ),
    );
  }

  Future<void> _openEditExpense(Expense expense) async {
    final store = context.read<SpendStore>();
    final result = await Navigator.of(context).push<ExpenseFormResult>(
      MaterialPageRoute<ExpenseFormResult>(
        builder: (_) => AddExpenseScreen(existingExpense: expense),
      ),
    );
    if (!mounted) return;
    final deleted = result?.deletedExpense;
    if (deleted != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Deleted ${CurrencyFormatter.formatPaise(deleted.amountPaise)}',
          ),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => store.restoreExpense(deleted),
          ),
        ),
      );
    }
  }

  Future<void> _openAddCategory() async {
    final store = context.read<SpendStore>();
    final result = await CategorySheet.show(
      context,
      canDelete: false,
    );
    if (result == null || !mounted) return;
    await store.addCategory(
      name: result.name,
      iconKey: result.iconKey,
      colorValue: result.colorValue,
    );
  }

  Future<void> _openEditCategory(SpendCategory category) async {
    final store = context.read<SpendStore>();
    final result = await CategorySheet.show(
      context,
      existing: category,
      canDelete: store.categories.length > 1,
    );
    if (result == null || !mounted) return;

    if (result.deleted) {
      await store.deleteCategory(category.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted "${category.name}"')),
        );
      }
      return;
    }

    await store.updateCategory(
      category.copyWith(
        name: result.name,
        iconKey: result.iconKey,
        colorValue: result.colorValue,
      ),
    );
  }

  void _cycleThemeMode() {
    final store = context.read<SpendStore>();
    final next = switch (store.themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    store.setThemeMode(next);
  }

  Future<void> _handleScanAndPay() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ScanPayScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final store = context.watch<SpendStore>();

    final themeIcon = switch (store.themeMode) {
      ThemeMode.system => Icons.brightness_auto_outlined,
      ThemeMode.light => Icons.light_mode_outlined,
      ThemeMode.dark => Icons.dark_mode_outlined,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(
          store.profile.hasName
              ? 'Hi, ${store.profile.name}'
              : 'SpendTrack',
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Switch theme (${store.themeMode.name})',
            onPressed: _cycleThemeMode,
            icon: Icon(themeIcon),
          ),
          IconButton(
            tooltip: 'Add expense',
            onPressed: () => _openAddExpense(),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      body: store.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: <Widget>[
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: store.refresh,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.xxl,
                      ),
                      children: <Widget>[
                        // In-app update notification banner (shown when a newer GitHub release exists)
                        if (store.availableUpdate != null) ...<Widget>[
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.system_update_outlined,
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Update available (${store.availableUpdate!.displayVersion})',
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          color: theme
                                              .colorScheme.onPrimaryContainer,
                                        ),
                                      ),
                                      Text(
                                        'Tap to install. Your existing data stays safe.',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: theme
                                              .colorScheme.onPrimaryContainer,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                    ),
                                  ),
                                  onPressed: () => UpdateDialog.show(
                                    context,
                                    update: store.availableUpdate!,
                                  ),
                                  child: const Text('Update'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        // Hero summary card
                        _SpendSummaryCard(
                          todayPaise: store.todayTotalPaise,
                          weekPaise: store.weekTotalPaise,
                          monthPaise: store.monthTotalPaise,
                          monthlyBudgetPaise: store.profile.monthlyBudgetPaise,
                          safeToSpend: store.safeToSpendToday,
                        ),

                        // Budget 80% / 100% alerts
                        if (store.activeBudgetAlerts.isNotEmpty) ...<Widget>[
                          const SizedBox(height: AppSpacing.md),
                          for (var i = 0;
                              i < store.activeBudgetAlerts.length;
                              i++) ...<Widget>[
                            if (i > 0) const SizedBox(height: AppSpacing.sm),
                            BudgetBanner(alert: store.activeBudgetAlerts[i]),
                          ],
                        ],

                        // Pending payments section (always surfaced when non-empty)
                        if (store.pendingExpenses.isNotEmpty) ...<Widget>[
                          const SizedBox(height: AppSpacing.xxl),
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.schedule,
                                size: 18,
                                color: colors.warning,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Text(
                                'Pending payments (${store.pendingExpenses.length})',
                                style: theme.textTheme.titleMedium,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          for (final pending
                              in store.pendingExpenses) ...<Widget>[
                            ExpenseTile(
                              expense: pending,
                              category: store.categoryById(pending.categoryId),
                              onMarkSuccess: () => store.updateExpenseStatus(
                                pending.id,
                                PaymentStatus.success,
                              ),
                              onMarkFailed: () => store.updateExpenseStatus(
                                pending.id,
                                PaymentStatus.failed,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                        ],

                        // Categories section
                        const SizedBox(height: AppSpacing.xxl),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'Quick add by category',
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _isEditingCategories = !_isEditingCategories;
                                });
                              },
                              child: Text(
                                _isEditingCategories ? 'Done' : 'Edit',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _CategoryGrid(
                          categories: store.categories,
                          isEditing: _isEditingCategories,
                          onTapCategory: (cat) {
                            if (_isEditingCategories) {
                              _openEditCategory(cat);
                            } else {
                              _openAddExpense(categoryId: cat.id);
                            }
                          },
                          onLongPressCategory: _openEditCategory,
                          onAddCategory: _openAddCategory,
                        ),

                        // Recent 5 expenses
                        const SizedBox(height: AppSpacing.xxl),
                        Text(
                          'Recent expenses',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (store.recentExpenses.isEmpty)
                          EmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: 'No expenses yet',
                            subtitle:
                                'Tap any category above or Scan & Pay to log your first expense.',
                            actionLabel: 'Add cash expense',
                            onAction: () => _openAddExpense(),
                          )
                        else
                          for (final expense in store.recentExpenses) ...<Widget>[
                            ExpenseTile(
                              expense: expense,
                              category: store.categoryById(expense.categoryId),
                              onTap: () => _openEditExpense(expense),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                      ],
                    ),
                  ),
                ),

                // Thumb-zone primary Scan & Pay CTA
                Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    border: Border(top: BorderSide(color: colors.border)),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _handleScanAndPay,
                      icon: const Icon(Icons.qr_code_scanner, size: 22),
                      label: const Text('Scan & Pay'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _SpendSummaryCard extends StatelessWidget {
  const _SpendSummaryCard({
    required this.todayPaise,
    required this.weekPaise,
    required this.monthPaise,
    this.monthlyBudgetPaise,
    this.safeToSpend,
  });

  final int todayPaise;
  final int weekPaise;
  final int monthPaise;
  final int? monthlyBudgetPaise;
  final SafeToSpendInfo? safeToSpend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final hasBudget = monthlyBudgetPaise != null && monthlyBudgetPaise! > 0;
    final budgetRatio = hasBudget ? monthPaise / monthlyBudgetPaise! : 0.0;
    final progressColor = budgetRatio >= 1.0
        ? colors.danger
        : budgetRatio >= 0.8
            ? colors.warning
            : theme.colorScheme.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Spent today',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              CurrencyFormatter.formatPaise(todayPaise),
              style: theme.textTheme.displaySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            Divider(height: 1, color: colors.border),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('This week', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.formatPaise(weekPaise),
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: colors.border,
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('This month', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.formatPaise(monthPaise),
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (hasBudget) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Text(
                    'Monthly budget',
                    style: theme.textTheme.bodySmall,
                  ),
                  const Spacer(),
                  Text(
                    '${(budgetRatio * 100).round()}% of ${CurrencyFormatter.formatPaise(monthlyBudgetPaise!)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: progressColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: budgetRatio.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: colors.surfaceTonal,
                  color: progressColor,
                ),
              ),
              if (safeToSpend != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceTonal,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Safe to spend today',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              safeToSpend!.isOverBudget
                                  ? 'Over monthly budget by ${CurrencyFormatter.formatPaise(safeToSpend!.overBudgetByPaise)}'
                                  : '${CurrencyFormatter.formatPaise(safeToSpend!.remainingMonthPaise)} left across ${safeToSpend!.daysLeftIncludingToday} ${safeToSpend!.daysLeftIncludingToday == 1 ? 'day' : 'days'} (incl. today)',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        CurrencyFormatter.formatPaise(
                          safeToSpend!.safeTodayPaise,
                        ),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: progressColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.categories,
    required this.isEditing,
    required this.onTapCategory,
    required this.onLongPressCategory,
    required this.onAddCategory,
  });

  final List<SpendCategory> categories;
  final bool isEditing;
  final ValueChanged<SpendCategory> onTapCategory;
  final ValueChanged<SpendCategory> onLongPressCategory;
  final VoidCallback onAddCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: categories.length + 1,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisSpacing: AppSpacing.sm,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, index) {
        if (index == categories.length) {
          return Material(
            color: colors.surfaceTonal,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(color: colors.border),
            ),
            child: InkWell(
              onTap: onAddCategory,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.add,
                      size: 24,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Add',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final cat = categories[index];
        return Material(
          color: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(
              color: isEditing ? theme.colorScheme.primary : colors.border,
              width: isEditing ? 1.4 : 1,
            ),
          ),
          child: InkWell(
            onTap: () => onTapCategory(cat),
            onLongPress: () => onLongPressCategory(cat),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Stack(
              children: <Widget>[
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.sm,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: cat.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Icon(cat.icon, color: cat.color, size: 20),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          cat.name,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                if (isEditing)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Icon(
                      Icons.edit_outlined,
                      size: 14,
                      color: theme.colorScheme.primary,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
