import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/models/expense.dart';

enum ReportPeriodType { weekly, monthly }

class CategoryBreakdownItem {
  const CategoryBreakdownItem({
    required this.categoryId,
    required this.name,
    required this.colorValue,
    required this.totalPaise,
    required this.percentage,
  });

  final String categoryId;
  final String name;
  final int colorValue;
  final int totalPaise;
  final double percentage;
}

class DailyBucket {
  const DailyBucket({
    required this.date,
    required this.label,
    required this.totalPaise,
  });

  final DateTime date;
  final String label;
  final int totalPaise;
}

class PeriodReport {
  const PeriodReport({
    required this.periodType,
    required this.startInclusive,
    required this.endExclusive,
    required this.totalPaise,
    required this.previousTotalPaise,
    required this.dailyAveragePaise,
    required this.biggestExpense,
    required this.categoryBreakdown,
    required this.dailyBuckets,
    required this.confirmedExpenses,
  });

  final ReportPeriodType periodType;
  final DateTime startInclusive;
  final DateTime endExclusive;
  final int totalPaise;
  final int previousTotalPaise;
  final int dailyAveragePaise;
  final Expense? biggestExpense;
  final List<CategoryBreakdownItem> categoryBreakdown;
  final List<DailyBucket> dailyBuckets;
  final List<Expense> confirmedExpenses;

  /// Percentage change vs previous period, or null if previous period was 0.
  double? get changePercent {
    if (previousTotalPaise == 0) return null;
    return ((totalPaise - previousTotalPaise) / previousTotalPaise) * 100.0;
  }

  int get deltaPaise => totalPaise - previousTotalPaise;
}

class ReportCalculator {
  ReportCalculator._();

  static const List<String> _weekdayLabels = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// Returns [startInclusive, endExclusive) for a Monday-to-Sunday week.
  /// [offset] = 0 is the current week; -1 is previous week, etc.
  static (DateTime, DateTime) weekBounds(DateTime anchor, int offset) {
    final today = DateTime(anchor.year, anchor.month, anchor.day);
    final thisMonday = today.subtract(Duration(days: today.weekday - DateTime.monday));
    final start = thisMonday.add(Duration(days: offset * 7));
    final end = start.add(const Duration(days: 7));
    return (start, end);
  }

  /// Returns [startInclusive, endExclusive) for a calendar month.
  /// [offset] = 0 is the current month; -1 is previous month, etc.
  static (DateTime, DateTime) monthBounds(DateTime anchor, int offset) {
    final start = DateTime(anchor.year, anchor.month + offset, 1);
    final end = DateTime(start.year, start.month + 1, 1);
    return (start, end);
  }

  static PeriodReport compute({
    required ReportPeriodType periodType,
    required DateTime startInclusive,
    required DateTime endExclusive,
    required List<Expense> currentExpenses,
    required List<Expense> previousExpenses,
    required List<SpendCategory> categories,
    required DateTime now,
  }) {
    final confirmedCurrent = currentExpenses
        .where((e) => e.status == PaymentStatus.success)
        .toList();
    final confirmedPrevious = previousExpenses
        .where((e) => e.status == PaymentStatus.success)
        .toList();

    final totalPaise = confirmedCurrent.fold<int>(
      0,
      (sum, e) => sum + e.amountPaise,
    );
    final previousTotalPaise = confirmedPrevious.fold<int>(
      0,
      (sum, e) => sum + e.amountPaise,
    );

    final totalDays = endExclusive.difference(startInclusive).inDays;
    final today = DateTime(now.year, now.month, now.day);
    final int divisorDays;
    if (!today.isBefore(startInclusive) && today.isBefore(endExclusive)) {
      divisorDays = today.difference(startInclusive).inDays + 1;
    } else {
      divisorDays = totalDays > 0 ? totalDays : 1;
    }
    final dailyAveragePaise =
        divisorDays > 0 ? (totalPaise / divisorDays).round() : 0;

    Expense? biggest;
    for (final e in confirmedCurrent) {
      if (biggest == null || e.amountPaise > biggest.amountPaise) {
        biggest = e;
      }
    }

    // Category breakdown
    final catMap = <String, SpendCategory>{
      for (final c in categories) c.id: c,
    };
    final totalsByCat = <String, int>{};
    for (final e in confirmedCurrent) {
      totalsByCat[e.categoryId] =
          (totalsByCat[e.categoryId] ?? 0) + e.amountPaise;
    }

    final breakdown = totalsByCat.entries.map((entry) {
      final cat = catMap[entry.key];
      final pct = totalPaise > 0 ? (entry.value / totalPaise) * 100.0 : 0.0;
      return CategoryBreakdownItem(
        categoryId: entry.key,
        name: cat?.name ?? 'Other',
        colorValue: cat?.colorValue ?? 0xFF0D7A5F,
        totalPaise: entry.value,
        percentage: pct,
      );
    }).toList()
      ..sort((a, b) => b.totalPaise.compareTo(a.totalPaise));

    // Daily buckets
    final totalsByDayOffset = <int, int>{};
    for (final e in confirmedCurrent) {
      final dayDate = DateTime(e.dateTime.year, e.dateTime.month, e.dateTime.day);
      final dayIndex = dayDate.difference(startInclusive).inDays;
      if (dayIndex >= 0 && dayIndex < totalDays) {
        totalsByDayOffset[dayIndex] =
            (totalsByDayOffset[dayIndex] ?? 0) + e.amountPaise;
      }
    }

    final buckets = <DailyBucket>[];
    for (var i = 0; i < totalDays; i++) {
      final d = startInclusive.add(Duration(days: i));
      final label = periodType == ReportPeriodType.weekly
          ? _weekdayLabels[d.weekday - 1]
          : '${d.day}';
      buckets.add(
        DailyBucket(
          date: d,
          label: label,
          totalPaise: totalsByDayOffset[i] ?? 0,
        ),
      );
    }

    return PeriodReport(
      periodType: periodType,
      startInclusive: startInclusive,
      endExclusive: endExclusive,
      totalPaise: totalPaise,
      previousTotalPaise: previousTotalPaise,
      dailyAveragePaise: dailyAveragePaise,
      biggestExpense: biggest,
      categoryBreakdown: breakdown,
      dailyBuckets: buckets,
      confirmedExpenses: confirmedCurrent,
    );
  }
}
