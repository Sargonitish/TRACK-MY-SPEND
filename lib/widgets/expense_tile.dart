import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/theme/app_tokens.dart';

class ExpenseTile extends StatelessWidget {
  const ExpenseTile({
    super.key,
    required this.expense,
    required this.category,
    this.onTap,
    this.onMarkSuccess,
    this.onMarkFailed,
  });

  final Expense expense;
  final SpendCategory? category;
  final VoidCallback? onTap;
  final VoidCallback? onMarkSuccess;
  final VoidCallback? onMarkFailed;

  static final DateFormat _dateFormat = DateFormat('d MMM, h:mm a');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final catColor = category?.color ?? theme.colorScheme.primary;
    final catIcon = category?.icon ?? Icons.category_outlined;
    final catName = category?.name ?? 'Other';

    final primaryLabel = (expense.note != null && expense.note!.isNotEmpty)
        ? expense.note!
        : (expense.payeeName != null && expense.payeeName!.isNotEmpty)
            ? expense.payeeName!
            : catName;

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Icon(catIcon, color: catColor, size: 22),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          primaryLabel,
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                '$catName  ${_dateFormat.format(expense.dateTime)}',
                                style: theme.textTheme.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            _MetaPill(
                              label: expense.method == PaymentMethod.upi
                                  ? 'UPI'
                                  : 'Cash',
                              bgColor: colors.surfaceTonal,
                              fgColor: colors.inkMuted,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        CurrencyFormatter.formatPaise(expense.amountPaise),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: expense.status == PaymentStatus.failed
                              ? colors.inkMuted
                              : theme.colorScheme.onSurface,
                          decoration: expense.status == PaymentStatus.failed
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (expense.status != PaymentStatus.success) ...<Widget>[
                        const SizedBox(height: 3),
                        _MetaPill(
                          label: expense.status == PaymentStatus.pending
                              ? 'Pending'
                              : 'Failed',
                          bgColor: expense.status == PaymentStatus.pending
                              ? colors.warningBg
                              : colors.dangerBg,
                          fgColor: expense.status == PaymentStatus.pending
                              ? colors.warning
                              : colors.danger,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              if (expense.status == PaymentStatus.pending &&
                  (onMarkSuccess != null || onMarkFailed != null)) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    if (onMarkSuccess != null)
                      Expanded(
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                          ),
                          onPressed: onMarkSuccess,
                          child: const Text('Mark paid'),
                        ),
                      ),
                    if (onMarkSuccess != null && onMarkFailed != null)
                      const SizedBox(width: AppSpacing.sm),
                    if (onMarkFailed != null)
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            foregroundColor: theme.colorScheme.error,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                          ),
                          onPressed: onMarkFailed,
                          child: const Text('Mark failed'),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    required this.bgColor,
    required this.fgColor,
  });

  final String label;
  final Color bgColor;
  final Color fgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fgColor,
        ),
      ),
    );
  }
}
