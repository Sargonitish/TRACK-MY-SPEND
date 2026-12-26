import 'package:flutter/foundation.dart';

@immutable
class SafeToSpendInfo {
  const SafeToSpendInfo({
    required this.safeTodayPaise,
    required this.remainingMonthPaise,
    required this.daysLeftIncludingToday,
    required this.isOverBudget,
    required this.overBudgetByPaise,
  });

  final int safeTodayPaise;
  final int remainingMonthPaise;
  final int daysLeftIncludingToday;
  final bool isOverBudget;
  final int overBudgetByPaise;
}

class BudgetCalculator {
  BudgetCalculator._();

  /// Computes "Safe to spend today" = money left in monthly budget / days left
  /// in the month (including today). Returns null when no monthly budget is set.
  static SafeToSpendInfo? computeSafeToSpendToday({
    required int? monthlyBudgetPaise,
    required int monthConfirmedPaise,
    required DateTime now,
  }) {
    if (monthlyBudgetPaise == null || monthlyBudgetPaise <= 0) {
      return null;
    }

    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = (daysInMonth - now.day + 1).clamp(1, daysInMonth);
    final remaining = monthlyBudgetPaise - monthConfirmedPaise;

    if (remaining <= 0) {
      return SafeToSpendInfo(
        safeTodayPaise: 0,
        remainingMonthPaise: 0,
        daysLeftIncludingToday: daysLeft,
        isOverBudget: true,
        overBudgetByPaise: -remaining,
      );
    }

    return SafeToSpendInfo(
      safeTodayPaise: remaining ~/ daysLeft,
      remainingMonthPaise: remaining,
      daysLeftIncludingToday: daysLeft,
      isOverBudget: false,
      overBudgetByPaise: 0,
    );
  }
}
