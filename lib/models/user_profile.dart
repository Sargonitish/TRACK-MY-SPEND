import 'package:flutter/foundation.dart';

@immutable
class UserProfile {
  const UserProfile({
    this.name = '',
    this.monthlyBudgetPaise,
  });

  final String name;
  final int? monthlyBudgetPaise;

  bool get hasName => name.trim().isNotEmpty;
  bool get hasMonthlyBudget =>
      monthlyBudgetPaise != null && monthlyBudgetPaise! > 0;

  UserProfile copyWith({
    String? name,
    int? monthlyBudgetPaise,
    bool clearMonthlyBudget = false,
  }) {
    return UserProfile(
      name: name ?? this.name,
      monthlyBudgetPaise: clearMonthlyBudget
          ? null
          : (monthlyBudgetPaise ?? this.monthlyBudgetPaise),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'name': name,
      'monthlyBudgetPaise': monthlyBudgetPaise,
    };
  }

  factory UserProfile.fromJson(Map<String, Object?> json) {
    final rawBudget = json['monthlyBudgetPaise'];
    return UserProfile(
      name: (json['name'] as String?) ?? '',
      monthlyBudgetPaise: rawBudget is num ? rawBudget.toInt() : null,
    );
  }
}

enum BudgetAlertLevel { warning80, exceeded100 }

@immutable
class BudgetAlert {
  const BudgetAlert({
    required this.label,
    required this.spentPaise,
    required this.budgetPaise,
    required this.level,
  });

  final String label;
  final int spentPaise;
  final int budgetPaise;
  final BudgetAlertLevel level;

  int get percent => budgetPaise > 0 ? ((spentPaise / budgetPaise) * 100).round() : 0;
}
