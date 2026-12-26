import 'package:material_ui/material_ui.dart';
import 'package:spendtrack/models/user_profile.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/theme/app_tokens.dart';

class BudgetBanner extends StatelessWidget {
  const BudgetBanner({
    super.key,
    required this.alert,
  });

  final BudgetAlert alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final isExceeded = alert.level == BudgetAlertLevel.exceeded100;

    final bg = isExceeded ? colors.dangerBg : colors.warningBg;
    final fg = isExceeded ? colors.danger : colors.warning;
    final icon =
        isExceeded ? Icons.error_outline : Icons.warning_amber_rounded;

    final spentStr = CurrencyFormatter.formatPaise(alert.spentPaise);
    final budgetStr = CurrencyFormatter.formatPaise(alert.budgetPaise);
    final message = isExceeded
        ? '${alert.label} budget reached (${alert.percent}%): $spentStr of $budgetStr'
        : '${alert.label} budget at ${alert.percent}%: $spentStr of $budgetStr';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: fg, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
