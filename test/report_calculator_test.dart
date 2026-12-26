import 'package:flutter_test/flutter_test.dart';
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/models/expense.dart';
import 'package:spendtrack/services/csv_export_service.dart';
import 'package:spendtrack/services/database_service.dart';
import 'package:spendtrack/services/report_calculator.dart';

void main() {
  group('ReportCalculator', () {
    test('weekBounds computes Monday to Sunday ranges', () {
      // 2026-12-25 is a Friday
      final anchor = DateTime(2026, 12, 25, 15, 0);
      final (start, end) = ReportCalculator.weekBounds(anchor, 0);
      expect(start, DateTime(2026, 12, 21)); // Monday
      expect(end, DateTime(2026, 12, 28)); // Next Monday

      final (prevStart, prevEnd) = ReportCalculator.weekBounds(anchor, -1);
      expect(prevStart, DateTime(2026, 12, 14));
      expect(prevEnd, DateTime(2026, 12, 21));
    });

    test('computes weekly totals, daily average, biggest, and comparison', () {
      final anchor = DateTime(2026, 12, 25); // Friday (5th day of Mon-Sun week)
      final (start, end) = ReportCalculator.weekBounds(anchor, 0);

      final current = <Expense>[
        Expense(
          id: 'e1',
          amountPaise: 30000,
          categoryId: 'food',
          method: PaymentMethod.cash,
          status: PaymentStatus.success,
          dateTime: DateTime(2026, 12, 21, 12, 0), // Mon
        ),
        Expense(
          id: 'e2',
          amountPaise: 70000,
          categoryId: 'shopping',
          method: PaymentMethod.upi,
          status: PaymentStatus.success,
          dateTime: DateTime(2026, 12, 23, 18, 0), // Wed
        ),
        // Pending must be excluded from totals
        Expense(
          id: 'e3',
          amountPaise: 99900,
          categoryId: 'bills',
          method: PaymentMethod.upi,
          status: PaymentStatus.pending,
          dateTime: DateTime(2026, 12, 24, 10, 0),
        ),
      ];

      final previous = <Expense>[
        Expense(
          id: 'p1',
          amountPaise: 50000,
          categoryId: 'food',
          method: PaymentMethod.cash,
          status: PaymentStatus.success,
          dateTime: DateTime(2026, 12, 15, 12, 0),
        ),
      ];

      final report = ReportCalculator.compute(
        periodType: ReportPeriodType.weekly,
        startInclusive: start,
        endExclusive: end,
        currentExpenses: current,
        previousExpenses: previous,
        categories: DatabaseService.defaultCategories,
        now: anchor,
      );

      expect(report.totalPaise, 100000);
      expect(report.previousTotalPaise, 50000);
      expect(report.changePercent, closeTo(100.0, 0.01));
      // 5 elapsed days (Mon..Fri): 100000 / 5 = 20000 paise/day
      expect(report.dailyAveragePaise, 20000);
      expect(report.biggestExpense?.id, 'e2');
      expect(report.categoryBreakdown.length, 2);
      expect(report.categoryBreakdown.first.categoryId, 'shopping');
      expect(report.categoryBreakdown.first.percentage, closeTo(70.0, 0.01));
      expect(report.dailyBuckets.length, 7);
      expect(report.dailyBuckets[0].totalPaise, 30000); // Mon
      expect(report.dailyBuckets[2].totalPaise, 70000); // Wed
    });
  });

  group('CsvExportService', () {
    test('builds properly escaped RFC-4180 CSV', () {
      final cats = <String, SpendCategory>{
        for (final c in DatabaseService.defaultCategories) c.id: c,
      };
      final csv = CsvExportService.buildCsv(
        expenses: <Expense>[
          Expense(
            id: 'c1',
            amountPaise: 12550,
            categoryId: 'food',
            note: 'Coffee, "large" cup',
            payeeName: 'Cafe',
            upiId: 'cafe@okicici',
            method: PaymentMethod.upi,
            status: PaymentStatus.success,
            dateTime: DateTime(2026, 12, 25, 9, 5),
          ),
        ],
        categoryMap: cats,
      );

      final lines = csv.trim().split('\n');
      expect(lines.length, 2);
      expect(
        lines[0].trim(),
        'Date,Time,Category,Amount (INR),Method,Status,Payee,UPI ID,Note',
      );
      expect(
        lines[1].trim(),
        '2026-12-25,09:05,Food,125.50,UPI,success,Cafe,cafe@okicici,"Coffee, ""large"" cup"',
      );
    });
  });
}
