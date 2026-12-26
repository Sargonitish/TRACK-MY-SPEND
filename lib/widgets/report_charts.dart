import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/services/report_calculator.dart';
import 'package:spendtrack/theme/app_tokens.dart';

class CategoryPieChartCard extends StatelessWidget {
  const CategoryPieChartCard({
    super.key,
    required this.items,
    required this.totalPaise,
  });

  final List<CategoryBreakdownItem> items;
  final int totalPaise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Spending by category', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              height: 196,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 52,
                      startDegreeOffset: -90,
                      sections: items.map((item) {
                        return PieChartSectionData(
                          value: item.totalPaise.toDouble(),
                          color: Color(item.colorValue),
                          radius: 36,
                          showTitle: false,
                        );
                      }).toList(),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text('Total', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.formatPaise(totalPaise),
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Divider(height: 1, color: colors.border),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < items.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              Row(
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Color(items[i].colorValue),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      items[i].name,
                      style: theme.textTheme.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${items[i].percentage.round()}%',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    CurrencyFormatter.formatPaise(items[i].totalPaise),
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class DailyBarChartCard extends StatelessWidget {
  const DailyBarChartCard({
    super.key,
    required this.buckets,
    required this.periodType,
  });

  final List<DailyBucket> buckets;
  final ReportPeriodType periodType;

  static final DateFormat _tooltipDate = DateFormat('d MMM');

  String _compactRupees(double paise) {
    final rupees = paise / 100.0;
    if (rupees >= 100000) {
      return '₹${(rupees / 100000).toStringAsFixed(1)}L';
    }
    if (rupees >= 1000) {
      return '₹${(rupees / 1000).toStringAsFixed(rupees % 1000 == 0 ? 0 : 1)}k';
    }
    return '₹${rupees.round()}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;

    final maxPaise = buckets.fold<int>(
      0,
      (maxVal, b) => math.max(maxVal, b.totalPaise),
    );
    final maxY = maxPaise <= 0 ? 10000.0 : (maxPaise * 1.2);
    final barWidth = periodType == ReportPeriodType.weekly ? 22.0 : 6.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Daily spending', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  minY: 0,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY / 4,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: colors.border,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => theme.colorScheme.secondary,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final bucket = buckets[group.x.toInt()];
                        return BarTooltipItem(
                          '${_tooltipDate.format(bucket.date)}\n'
                          '${CurrencyFormatter.formatPaise(bucket.totalPaise)}',
                          TextStyle(
                            color: theme.colorScheme.onSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        interval: maxY / 4,
                        getTitlesWidget: (value, meta) {
                          if (value <= 0) {
                            return const SizedBox.shrink();
                          }
                          return Text(
                            _compactRupees(value),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= buckets.length) {
                            return const SizedBox.shrink();
                          }
                          final showLabel =
                              periodType == ReportPeriodType.weekly ||
                                  index == 0 ||
                                  (index + 1) % 5 == 0 ||
                                  index == buckets.length - 1;
                          if (!showLabel) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              buckets[index].label,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: <BarChartGroupData>[
                    for (var i = 0; i < buckets.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: <BarChartRodData>[
                          BarChartRodData(
                            toY: buckets[i].totalPaise.toDouble(),
                            width: barWidth,
                            color: buckets[i].totalPaise > 0
                                ? theme.colorScheme.primary
                                : colors.surfaceTonal,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
