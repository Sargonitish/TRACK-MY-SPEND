import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/services/backup_service.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/theme/app_tokens.dart';
import 'package:spendtrack/widgets/update_dialog.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _monthlyBudgetController =
      TextEditingController();
  bool _initialized = false;
  bool _busyBackup = false;
  bool _checkingUpdate = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final profile = context.read<SpendStore>().profile;
      _nameController.text = profile.name;
      if (profile.hasMonthlyBudget) {
        _monthlyBudgetController.text =
            CurrencyFormatter.paiseToInputString(profile.monthlyBudgetPaise!);
      }
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _monthlyBudgetController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final store = context.read<SpendStore>();
    final budgetText = _monthlyBudgetController.text.trim();
    int? budgetPaise;
    if (budgetText.isNotEmpty) {
      budgetPaise = CurrencyFormatter.parseRupeesToPaise(budgetText);
      if (budgetPaise == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enter a valid monthly budget greater than ₹0'),
          ),
        );
        return;
      }
    }

    await store.updateProfile(
      name: _nameController.text,
      monthlyBudgetPaise: budgetPaise,
    );
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile and monthly budget saved')),
    );
  }

  Future<void> _editCategoryBudget(SpendCategory category) async {
    final controller = TextEditingController(
      text: category.budgetPaise != null && category.budgetPaise! > 0
          ? CurrencyFormatter.paiseToInputString(category.budgetPaise!)
          : '',
    );

    final result = await showDialog<int?>(
      context: context,
      builder: (dialogContext) {
        String? errorText;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('${category.name} monthly budget'),
              content: TextField(
                controller: controller,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  hintText: 'Leave empty for no limit',
                  errorText: errorText,
                ),
              ),
              actions: <Widget>[
                if (category.budgetPaise != null)
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(-1),
                    child: const Text('Remove'),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(null),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                  onPressed: () {
                    final raw = controller.text.trim();
                    if (raw.isEmpty) {
                      Navigator.of(dialogContext).pop(-1);
                      return;
                    }
                    final paise = CurrencyFormatter.parseRupeesToPaise(raw);
                    if (paise == null) {
                      setDialogState(
                        () => errorText = 'Enter a valid amount > ₹0',
                      );
                      return;
                    }
                    Navigator.of(dialogContext).pop(paise);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
    if (result == null || !mounted) return;

    await context.read<SpendStore>().setCategoryBudget(
          category.id,
          result == -1 ? null : result,
        );
  }

  Future<void> _exportBackup() async {
    if (_busyBackup) return;
    setState(() => _busyBackup = true);
    try {
      final store = context.read<SpendStore>();
      final allExpenses = await store.queryExpenses();
      await BackupService.exportBackupAndShare(
        profile: store.profile,
        categories: store.categories,
        expenses: allExpenses,
        upiCategoryMap: store.upiCategoryMap,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (_busyBackup) return;
    setState(() => _busyBackup = true);
    try {
      final backup = await BackupService.pickAndReadBackupFile();
      if (backup == null || !mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Restore backup?'),
          content: Text(
            'This will replace your current data with ${backup.categories.length} categories and ${backup.expenses.length} expenses from the backup file.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;
      final store = context.read<SpendStore>();
      await store.restoreFromBackup(backup);

      _nameController.text = store.profile.name;
      _monthlyBudgetController.text = store.profile.hasMonthlyBudget
          ? CurrencyFormatter.paiseToInputString(
              store.profile.monthlyBudgetPaise!,
            )
          : '';

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Restored ${backup.expenses.length} expenses and ${backup.categories.length} categories',
            ),
          ),
        );
      }
    } on BackupException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final update = await context.read<SpendStore>().checkForUpdates();
      if (!mounted) return;
      if (update != null) {
        await UpdateDialog.show(context, update: update);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('SpendTrack is up to date.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          title: const Text('Clear all data?'),
          content: const Text(
            'This permanently deletes all expenses, custom categories, and budgets on this device. Export a backup first if you want a copy.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
                minimumSize: const Size(0, 44),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Clear all data'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await context.read<SpendStore>().clearAllData();
    _nameController.clear();
    _monthlyBudgetController.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All local data cleared')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final store = context.watch<SpendStore>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxxl,
        ),
        children: <Widget>[
          // Basic info + monthly budget
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('Basic information', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 32,
                    decoration: const InputDecoration(
                      labelText: 'Your name (optional)',
                      prefixIcon: Icon(Icons.person_outline, size: 20),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _monthlyBudgetController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Monthly budget (optional)',
                      prefixText: '₹ ',
                      hintText: 'For example: 15000',
                      helperText:
                          'SpendTrack warns you at 80% and 100% of your monthly budget.',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: _saveProfile,
                    child: const Text('Save'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // Appearance
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Appearance', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const <ButtonSegment<ThemeMode>>[
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          label: Text('System'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          label: Text('Light'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          label: Text('Dark'),
                        ),
                      ],
                      selected: <ThemeMode>{store.themeMode},
                      onSelectionChanged: (selection) {
                        store.setThemeMode(selection.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // Category budgets
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Category budgets (optional)',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Tap any category to set or clear a monthly limit.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (var i = 0; i < store.categories.length; i++) ...<Widget>[
                    if (i > 0) Divider(height: 1, color: colors.border),
                    _CategoryBudgetRow(
                      category: store.categories[i],
                      spentPaise:
                          store.monthCategoryTotalsPaise[store.categories[i].id] ??
                              0,
                      onTap: () => _editCategoryBudget(store.categories[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // Backup & Restore
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('Backup and data', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'All data stays offline on your phone. Export a JSON backup anytime.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: _busyBackup ? null : _exportBackup,
                    icon: const Icon(Icons.upload_file_outlined),
                    label: const Text('Backup to file'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: _busyBackup ? null : _restoreBackup,
                    icon: const Icon(Icons.restore_outlined),
                    label: const Text('Restore from file'),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Divider(height: 1, color: colors.border),
                  const SizedBox(height: AppSpacing.lg),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                      side: BorderSide(color: theme.colorScheme.error),
                    ),
                    onPressed: _confirmClearAll,
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: const Text('Clear all data'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // App updates
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('App updates', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Installed version: ${store.installedVersionLabel}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: _checkingUpdate ? null : _checkForUpdates,
                    icon: _checkingUpdate
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.system_update_outlined),
                    label: Text(
                      _checkingUpdate
                          ? 'Checking for updates...'
                          : 'Check for updates',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBudgetRow extends StatelessWidget {
  const _CategoryBudgetRow({
    required this.category,
    required this.spentPaise,
    required this.onTap,
  });

  final SpendCategory category;
  final int spentPaise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final budget = category.budgetPaise;
    final hasBudget = budget != null && budget > 0;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: category.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(category.icon, color: category.color, size: 18),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(category.name, style: theme.textTheme.titleSmall),
                  Text(
                    hasBudget
                        ? '${CurrencyFormatter.formatPaise(spentPaise)} of ${CurrencyFormatter.formatPaise(budget)} this month'
                        : 'No budget set',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.inkMuted, size: 20),
          ],
        ),
      ),
    );
  }
}
