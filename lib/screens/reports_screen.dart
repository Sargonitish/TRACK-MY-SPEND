import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:spendtrack/providers/spend_store.dart';
import 'package:spendtrack/services/csv_export_service.dart';
import 'package:spendtrack/services/currency_formatter.dart';
import 'package:spendtrack/services/report_calculator.dart';
import 'package:spendtrack/theme/app_tokens.dart';
import 'package:spendtrack/widgets/empty_state.dart';
import 'package:spendtrack/widgets/report_charts.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportPeriodType _periodType = ReportPeriodType.weekly;
  int _weekOffset = 0;
  int _monthOffset = 0;
  PeriodReport? _report;
  bool _isLoading = true;
  bool _isExporting = false;
  SpendStore? _observedStore;

  static final DateFormat _weekRangeFormat = DateFormat('d MMM');
  static final DateFormat _monthFormat = DateFormat('MMMM yyyy');
  static final DateFormat _expenseDateFormat = DateFormat('d MMM');

  int get _currentOffset =>
      _periodType == ReportPeriodType.weekly ? _weekOffset : _monthOffset;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = context.read<SpendStore>();
    if (_observedStore != store) {
      _observedStore?.removeListener(_onStoreChanged);
      _observedStore = store;
      _observedStore!.addListener(_onStoreChanged);
      _loadReport();
    }
  }

  @override
  void dispose() {
    _observedStore?.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (!mounted) return;
    _loadReport();
  }

  Future<void> _loadReport() async {
    final store = _observedStore;
    if (store == null) return;

    final now = DateTime.now();
    final (start, end) = _periodType == ReportPeriodType.weekly
        ? ReportCalculator.weekBounds(now, _weekOffset)
        : ReportCalculator.monthBounds(now, _monthOffset);

    final (prevStart, prevEnd) = _periodType == ReportPeriodType.weekly
        ? ReportCalculator.weekBounds(now, _weekOffset - 1)
        : ReportCalculator.monthBounds(now, _monthOffset - 1);

    final results = await Future.wait<List<dynamic>>(<Future<List<dynamic>>>[
      store.queryExpenses(startInclusive: start, endExclusive: end),
      store.queryExpenses(startInclusive: prevStart, endExclusive: prevEnd),
    ]);

    if (!mounted) return;
    final report = ReportCalculator.compute(
      periodType: _periodType,
      startInclusive: start,
      endExclusive: end,
      currentExpenses: results[0].cast(),
      previousExpenses: results[1].cast(),
      categories: store.categories,
      now: now,
    );

    setState(() {
      _report = report;
      _isLoading = false;
    });
  }

  void _stepPeriod(int delta) {
    setState(() {
      if (_periodType == ReportPeriodType.weekly) {
        _weekOffset = (_weekOffset + delta).clamp(-520, 0);
      } else {
        _monthOffset = (_monthOffset + delta).clamp(-120, 0);
      }
      _isLoading = true;
    });
    _loadReport();
  }

  String _periodTitle(PeriodReport report) {
    if (_periodType == ReportPeriodType.weekly) {
      final endDisplay =
          report.endExclusive.subtract(const Duration(days: 1));
      final base =
          '${_weekRangeFormat.format(report.startInclusive)} - ${_weekRangeFormat.format(endDisplay)}';
      if (_weekOffset == 0) return 'This week ($base)';
      if (_weekOffset == -1) return 'Last week ($base)';
      return base;
    }
    return _monthFormat.format(report.startInclusive);
  }

  String _comparisonText(PeriodReport report) {
    final prevLabel =
        _periodType == ReportPeriodType.weekly ? 'last week' : 'last month';
    if (report.previousTotalPaise == 0) {
      if (report.totalPaise == 0) return 'No spending in either period';
      return 'No confirmed spend in $prevLabel';
    }
    final pct = report.changePercent!.round();
    if (pct == 0) return 'Same as $prevLabel';
    final sign = pct > 0 ? '+' : '';
    return '$sign$pct% vs $prevLabel (${CurrencyFormatter.formatPaise(report.previousTotalPaise)})';
  }

  Future<void> _exportCsv() async {
    final report = _report;
    if (report == null || _isExporting) return;
    if (report.confirmedExpenses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No confirmed expenses to export')),
      );
      return;
    }

    setState(() => _isExporting = true);
    try {
      final store = context.read<SpendStore>();
      final prefix = _periodType == ReportPeriodType.weekly
          ? 'week_${DateFormat('yyyyMMdd').format(report.startInclusive)}'
          : 'month_${DateFormat('yyyyMM').format(report.startInclusive)}';
      await CsvExportService.exportAndShare(
        expenses: report.confirmedExpenses,
        categories: store.categories,
        fileNamePrefix: prefix,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final store = context.watch<SpendStore>();
    final report = _report;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Export CSV',
            onPressed: (_isExporting ||
                    report == null ||
                    report.confirmedExpenses.isEmpty)
                ? null
                : _exportCsv,
            icon: _isExporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // Weekly / Monthly segmented switcher
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ReportPeriodType>(
                segments: const <ButtonSegment<ReportPeriodType>>[
                  ButtonSegment<ReportPeriodType>(
                    value: ReportPeriodType.weekly,
                    label: Text('Weekly'),
                  ),
                  ButtonSegment<ReportPeriodType>(
                    value: ReportPeriodType.monthly,
                    label: Text('Monthly'),
                  ),
                ],
                selected: <ReportPeriodType>{_periodType},
                onSelectionChanged: (selection) {
                  setState(() {
                    _periodType = selection.first;
                    _isLoading = true;
                  });
                  _loadReport();
                },
              ),
            ),
          ),

          // Period navigation bar
          if (report != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: 'Previous period',
                    onPressed: () => _stepPeriod(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      _periodTitle(report),
                      style: theme.textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next period',
                    onPressed: _currentOffset < 0 ? () => _stepPeriod(1) : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),

          Expanded(
            child: _isLoading || report == null
                ? const Center(child: CircularProgressIndicator())
                : report.confirmedExpenses.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Center(
                          child: EmptyState(
                            icon: Icons.bar_chart_outlined,
                            title: 'No confirmed expenses',
                            subtitle:
                                'Spend recorded as confirmed in this period will appear here with charts and stats.',
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadReport,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.sm,
                            AppSpacing.lg,
                            AppSpacing.xxl,
                          ),
                          children: <Widget>[
                            // Hero total & comparison card
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Total spent',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      CurrencyFormatter.formatPaise(
                                        report.totalPaise,
                                      ),
                                      style: theme.textTheme.displaySmall,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    _ComparisonPill(
                                      text: _comparisonText(report),
                                      isHigher: report.deltaPaise > 0 &&
                                          report.previousTotalPaise > 0,
                                      isLower: report.deltaPaise < 0 &&
                                          report.previousTotalPaise > 0,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Daily average + Biggest expense row
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: Card(
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.all(AppSpacing.lg),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Daily average',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(
                                            CurrencyFormatter.formatPaise(
                                              report.dailyAveragePaise,
                                            ),
                                            style: theme.textTheme.titleMedium,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${report.confirmedExpenses.length} expenses',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Card(
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.all(AppSpacing.lg),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Biggest expense',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(
                                            CurrencyFormatter.formatPaise(
                                              report.biggestExpense!
                                                  .amountPaise,
                                            ),
                                            style: theme.textTheme.titleMedium,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${store.categoryById(report.biggestExpense!.categoryId)?.name ?? 'Other'}, ${_expenseDateFormat.format(report.biggestExpense!.dateTime)}',
                                            style: theme.textTheme.bodySmall,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Daily bar chart
                            DailyBarChartCard(
                              buckets: report.dailyBuckets,
                              periodType: _periodType,
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Category pie chart
                            CategoryPieChartCard(
                              items: report.categoryBreakdown,
                              totalPaise: report.totalPaise,
                            ),
                            const SizedBox(height: AppSpacing.lg),

                            // Export CSV button
                            OutlinedButton.icon(
                              onPressed: _isExporting ? null : _exportCsv,
                              icon: const Icon(Icons.download_outlined),
                              label: const Text('Export period to CSV'),
                            ),
                            if (colors.border != Colors.transparent)
                              const SizedBox(height: AppSpacing.sm),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _ComparisonPill extends StatelessWidget {
  const _ComparisonPill({
    required this.text,
    required this.isHigher,
    required this.isLower,
  });

  final String text;
  final bool isHigher;
  final bool isLower;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;

    final Color bg;
    final Color fg;
    final IconData icon;
    if (isHigher) {
      bg = colors.dangerBg;
      fg = colors.danger;
      icon = Icons.trending_up;
    } else if (isLower) {
      bg = theme.colorScheme.primaryContainer;
      fg = theme.colorScheme.onPrimaryContainer;
      icon = Icons.trending_down;
    } else {
      bg = colors.surfaceTonal;
      fg = colors.inkMuted;
      icon = Icons.remove;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
