import 'package:material_ui/material_ui.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/theme/app_tokens.dart';

enum PaymentConfirmChoice {
  yes,
  pending,
  retry,
  scanInUpiApp,
  copyUpiId,
  markFailed,
}

class PaymentConfirmSheet extends StatefulWidget {
  const PaymentConfirmSheet({
    super.key,
    required this.expense,
    this.canRetryDirectIntent = true,
  });

  final Expense expense;
  final bool canRetryDirectIntent;

  static Future<PaymentConfirmChoice?> show(
    BuildContext context, {
    required Expense expense,
    bool canRetryDirectIntent = true,
  }) {
    return showModalBottomSheet<PaymentConfirmChoice>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      builder: (_) => PaymentConfirmSheet(
        expense: expense,
        canRetryDirectIntent: canRetryDirectIntent,
      ),
    );
  }

  @override
  State<PaymentConfirmSheet> createState() => _PaymentConfirmSheetState();
}

class _PaymentConfirmSheetState extends State<PaymentConfirmSheet> {
  bool _showNoOptions = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final expense = widget.expense;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            _showNoOptions
                ? 'Payment did not go through'
                : 'Did the payment succeed?',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: colors.surfaceTonal,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        expense.payeeName ?? 'UPI Payee',
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (expense.upiId != null)
                        Text(
                          expense.upiId!,
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  CurrencyFormatter.formatPaise(expense.amountPaise),
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (!_showNoOptions) ...<Widget>[
            Text(
              'Only confirmed payments are counted in your totals.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop(PaymentConfirmChoice.yes),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Yes, payment succeeded'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, AppSpacing.minTouchTarget),
                foregroundColor: theme.colorScheme.error,
              ),
              onPressed: () => setState(() => _showNoOptions = true),
              icon: const Icon(Icons.close),
              label: const Text('No, it failed or was cancelled'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, AppSpacing.minTouchTarget),
              ),
              onPressed: () =>
                  Navigator.of(context).pop(PaymentConfirmChoice.pending),
              child: const Text('Pending (I will confirm later)'),
            ),
          ] else ...<Widget>[
            Text(
              'Choose how you want to continue with this same expense record:',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            if (widget.canRetryDirectIntent) ...<Widget>[
              FilledButton.icon(
                onPressed: () =>
                    Navigator.of(context).pop(PaymentConfirmChoice.retry),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry payment'),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop(PaymentConfirmChoice.scanInUpiApp),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Scan the same QR inside my UPI app'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop(PaymentConfirmChoice.copyUpiId),
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copy UPI ID'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                minimumSize: const Size(0, AppSpacing.minTouchTarget),
              ),
              onPressed: () =>
                  Navigator.of(context).pop(PaymentConfirmChoice.markFailed),
              child: const Text('Mark payment as failed'),
            ),
          ],
        ],
      ),
    );
  }
}
