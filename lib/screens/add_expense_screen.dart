import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/screens/scan_pay_screen.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/theme/app_tokens.dart';
import 'package:spendtrack/widgets/amount_keypad.dart';

class ExpenseFormResult {
  const ExpenseFormResult({
    this.saved = false,
    this.deletedExpense,
  });

  final bool saved;
  final Expense? deletedExpense;
}

class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({
    super.key,
    this.initialCategoryId,
    this.existingExpense,
  });

  final String? initialCategoryId;
  final Expense? existingExpense;

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  late final TextEditingController _noteController;
  late String _amountText;
  late String _selectedCategoryId;
  late DateTime _selectedDate;
  late PaymentStatus _selectedStatus;
  String? _amountError;
  bool _isSaving = false;

  static final DateFormat _dateLabelFormat = DateFormat('d MMM yyyy');

  bool get _isEditing => widget.existingExpense != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingExpense;
    final categories = context.read<SpendStore>().categories;

    _noteController = TextEditingController(text: existing?.note ?? '');
    _amountText = existing != null
        ? CurrencyFormatter.paiseToInputString(existing.amountPaise)
        : '';
    _selectedDate = existing?.dateTime ?? DateTime.now();
    _selectedStatus = existing?.status ?? PaymentStatus.success;

    final preferredCat = existing?.categoryId ?? widget.initialCategoryId;
    if (preferredCat != null && categories.any((c) => c.id == preferredCat)) {
      _selectedCategoryId = preferredCat;
    } else if (categories.isNotEmpty) {
      _selectedCategoryId = categories.first.id;
    } else {
      _selectedCategoryId = 'other';
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(now) ? now : _selectedDate,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedDate.hour,
          _selectedDate.minute,
        );
      });
    }
  }

  int? _validateAmount() {
    final paise = CurrencyFormatter.parseRupeesToPaise(_amountText);
    if (paise == null) {
      setState(() => _amountError = 'Enter an amount greater than ₹0');
      return null;
    }
    return paise;
  }

  Future<void> _saveExpense() async {
    if (_isSaving) return;
    final paise = _validateAmount();
    if (paise == null) return;

    setState(() => _isSaving = true);
    try {
      final store = context.read<SpendStore>();
      final cleanNote = _noteController.text.trim();

      if (_isEditing) {
        final updated = widget.existingExpense!.copyWith(
          amountPaise: paise,
          categoryId: _selectedCategoryId,
          note: cleanNote.isEmpty ? null : cleanNote,
          clearNote: cleanNote.isEmpty,
          dateTime: _selectedDate,
          status: _selectedStatus,
        );
        await store.updateExpense(updated);
        if (!mounted) return;
        Navigator.of(context).pop(const ExpenseFormResult(saved: true));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Expense updated')),
        );
      } else {
        await store.addCashExpense(
          amountPaise: paise,
          categoryId: _selectedCategoryId,
          note: cleanNote,
          dateTime: _selectedDate,
        );
        if (!mounted) return;
        final formatted = CurrencyFormatter.formatPaise(paise);
        Navigator.of(context).pop(const ExpenseFormResult(saved: true));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved $formatted as cash')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _deleteEditingExpense() async {
    if (_isSaving || !_isEditing) return;
    final expense = widget.existingExpense!;
    setState(() => _isSaving = true);
    try {
      await context.read<SpendStore>().deleteExpense(expense.id);
      if (!mounted) return;
      Navigator.of(context).pop(ExpenseFormResult(deletedExpense: expense));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _scanQrAndPay() async {
    final paise = _validateAmount();
    if (paise == null) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ScanPayScreen(
          initialAmountPaise: paise,
          initialCategoryId: _selectedCategoryId,
          initialNote: _noteController.text,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final categories = context.watch<SpendStore>().categories;

    final displayAmount = _amountText.isEmpty ? '0' : _amountText;
    final showStatusPicker = _isEditing &&
        (widget.existingExpense!.method == PaymentMethod.upi ||
            widget.existingExpense!.status != PaymentStatus.success);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit expense' : 'Add expense'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: ActionChip(
              avatar: const Icon(Icons.calendar_today_outlined, size: 16),
              label: Text(
                _isToday(_selectedDate)
                    ? 'Today'
                    : _dateLabelFormat.format(_selectedDate),
              ),
              onPressed: _pickDate,
            ),
          ),
          if (_isEditing)
            IconButton(
              tooltip: 'Delete expense',
              onPressed: _isSaving ? null : _deleteEditingExpense,
              icon: Icon(
                Icons.delete_outline,
                color: theme.colorScheme.error,
              ),
            ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Amount Display
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.xl,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(
                          color: _amountError != null
                              ? theme.colorScheme.error
                              : colors.border,
                        ),
                      ),
                      child: Column(
                        children: <Widget>[
                          Text(
                            'Amount',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '₹$displayAmount',
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontSize: 44,
                                color: _amountText.isEmpty
                                    ? colors.inkMuted
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                          if (_amountError != null) ...<Widget>[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              _amountError!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Category selector
                    Text('Category', style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: categories.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final cat = categories[index];
                          final selected = cat.id == _selectedCategoryId;
                          return ChoiceChip(
                            selected: selected,
                            showCheckmark: false,
                            avatar: Icon(
                              cat.icon,
                              size: 18,
                              color: selected
                                  ? theme.colorScheme.onPrimaryContainer
                                  : cat.color,
                            ),
                            label: Text(cat.name),
                            onSelected: (_) {
                              setState(() => _selectedCategoryId = cat.id);
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (showStatusPicker) ...<Widget>[
                      Text('Payment status', style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.sm),
                      SegmentedButton<PaymentStatus>(
                        segments: const <ButtonSegment<PaymentStatus>>[
                          ButtonSegment<PaymentStatus>(
                            value: PaymentStatus.success,
                            label: Text('Paid'),
                          ),
                          ButtonSegment<PaymentStatus>(
                            value: PaymentStatus.pending,
                            label: Text('Pending'),
                          ),
                          ButtonSegment<PaymentStatus>(
                            value: PaymentStatus.failed,
                            label: Text('Failed'),
                          ),
                        ],
                        selected: <PaymentStatus>{_selectedStatus},
                        onSelectionChanged: (selection) {
                          setState(() => _selectedStatus = selection.first);
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Optional note
                    TextField(
                      controller: _noteController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        hintText: 'Note (optional, e.g. Tea, Metro, Books)',
                        prefixIcon: Icon(Icons.notes_outlined, size: 20),
                        counterText: '',
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom one-hand keypad + action buttons
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border(top: BorderSide(color: colors.border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AmountKeypad(
                    value: _amountText,
                    onChanged: (next) {
                      setState(() {
                        _amountText = next;
                        if (_amountError != null) _amountError = null;
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_isEditing)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _isSaving ? null : _saveExpense,
                        icon: const Icon(Icons.check, size: 20),
                        label: const Text('Save changes'),
                      ),
                    )
                  else
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(
                                0,
                                AppSpacing.primaryButtonHeight,
                              ),
                            ),
                            onPressed: _isSaving ? null : _saveExpense,
                            icon: const Icon(Icons.payments_outlined, size: 20),
                            label: const Text('Save as cash'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _isSaving ? null : _scanQrAndPay,
                            icon: const Icon(Icons.qr_code_scanner, size: 20),
                            label: const Text('Scan QR & Pay'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
