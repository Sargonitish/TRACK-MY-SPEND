import 'package:material_ui/material_ui.dart';
import 'package:spendtrack/services/category_icons.dart';

@immutable
class SpendCategory {
  const SpendCategory({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.colorValue,
    this.budgetPaise,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String iconKey;
  final int colorValue;
  final int? budgetPaise;
  final int sortOrder;

  IconData get icon => categoryIconForKey(iconKey);
  Color get color => Color(colorValue);

  SpendCategory copyWith({
    String? id,
    String? name,
    String? iconKey,
    int? colorValue,
    int? budgetPaise,
    bool clearBudget = false,
    int? sortOrder,
  }) {
    return SpendCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      budgetPaise: clearBudget ? null : (budgetPaise ?? this.budgetPaise),
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'iconKey': iconKey,
      'colorValue': colorValue,
      'budgetPaise': budgetPaise,
      'sortOrder': sortOrder,
    };
  }

  factory SpendCategory.fromMap(Map<String, Object?> map) {
    return SpendCategory(
      id: map['id']! as String,
      name: map['name']! as String,
      iconKey: map['iconKey']! as String,
      colorValue: map['colorValue']! as int,
      budgetPaise: map['budgetPaise'] as int?,
      sortOrder: (map['sortOrder'] as int?) ?? 0,
    );
  }
}
