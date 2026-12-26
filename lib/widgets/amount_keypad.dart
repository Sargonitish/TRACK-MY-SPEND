import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:spendtrack/theme/app_tokens.dart';

class AmountKeypad extends StatelessWidget {
  const AmountKeypad({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  static const int _maxWholeDigits = 7;

  void _handleDigit(String digit) {
    HapticFeedback.selectionClick();
    if (value == '0') {
      onChanged(digit);
      return;
    }

    if (value.contains('.')) {
      final parts = value.split('.');
      if (parts[1].length >= 2) return;
      onChanged('$value$digit');
      return;
    }

    if (value.length >= _maxWholeDigits) return;
    onChanged('$value$digit');
  }

  void _handleDecimal() {
    HapticFeedback.selectionClick();
    if (value.contains('.')) return;
    if (value.isEmpty) {
      onChanged('0.');
    } else {
      onChanged('$value.');
    }
  }

  void _handleBackspace() {
    HapticFeedback.selectionClick();
    if (value.isEmpty) return;
    onChanged(value.substring(0, value.length - 1));
  }

  void _handleClear() {
    HapticFeedback.mediumImpact();
    onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _buildRow(context, const <String>['1', '2', '3']),
        const SizedBox(height: AppSpacing.sm),
        _buildRow(context, const <String>['4', '5', '6']),
        const SizedBox(height: AppSpacing.sm),
        _buildRow(context, const <String>['7', '8', '9']),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: _KeypadButton(
                label: '.',
                semanticsLabel: 'Decimal point',
                onTap: _handleDecimal,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _KeypadButton(
                label: '0',
                semanticsLabel: '0',
                onTap: () => _handleDigit('0'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _KeypadButton(
                icon: Icons.backspace_outlined,
                semanticsLabel: 'Backspace',
                onTap: _handleBackspace,
                onLongPress: _handleClear,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRow(BuildContext context, List<String> digits) {
    return Row(
      children: <Widget>[
        for (var i = 0; i < digits.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _KeypadButton(
              label: digits[i],
              semanticsLabel: digits[i],
              onTap: () => _handleDigit(digits[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({
    this.label,
    this.icon,
    required this.semanticsLabel,
    required this.onTap,
    this.onLongPress,
  });

  final String? label;
  final IconData? icon;
  final String semanticsLabel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;

    return Semantics(
      button: true,
      label: semanticsLabel,
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: colors.border),
        ),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: SizedBox(
            height: 54,
            child: Center(
              child: icon != null
                  ? Icon(
                      icon,
                      size: 22,
                      color: theme.colorScheme.onSurface,
                    )
                  : Text(
                      label!,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
