import 'dart:math' show max;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../data/analytics.dart';
import '../data/database.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';

const _green = Color(0xFF16A34A);
const _sky = Color(0xFF0EA5E9);

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late final loans = db.watchLoans();
  Period period = Period.month;
  DateTimeRange? custom;

  Future<void> pick(Period p) async {
    if (p == Period.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(now.year + 1, 12, 31),
        initialDateRange: custom,
      );
      if (picked == null) return;
      setState(() {
        custom = picked;
        period = Period.custom;
      });
    } else {
      setState(() => period = p);
    }
  }

  String rangeText(DateRange r) {
    final last = r.end.subtract(const Duration(days: 1));
    final same = last.year == r.start.year &&
        last.month == r.start.month &&
        last.day == r.start.day;
    return same
        ? formatDate(r.start)
        : '${formatDate(r.start)} - ${formatDate(last)}';
  }

  Widget pair(Widget a, Widget b) => Row(
        spacing: 12,
        children: [Expanded(child: a), Expanded(child: b)],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: StreamBuilder<List<LoanInfo>>(
        stream: loans,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Cannot load the data.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final r = buildReport(snapshot.data!, rangeFor(period, custom));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final p in Period.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(p.label),
                          selected: period == p,
                          onSelected: (_) => pick(p),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(rangeText(r.range),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
              pair(
                QlMetric(
                  label: 'Loans released',
                  value: money(r.released),
                  sub: '${r.releasedCount} loan(s)',
                  icon: Icons.north_east,
                  color: _sky,
                ),
                QlMetric(
                  label: 'Collections',
                  value: money(r.collected),
                  sub: '${r.collectedCount} payment(s)',
                  icon: Icons.south_west,
                ),
              ),
              pair(
                QlMetric(
                  label: 'Still to collect (today)',
                  value: money(r.outstanding),
                  sub: '${r.activeLoans} active loan(s)',
                  icon: Icons.hourglass_bottom,
                  color: const Color(0xFFF59E0B),
                ),
                QlMetric(
                  label: 'Overdue (today)',
                  value: money(r.overdueBalance),
                  sub: '${r.overdueCount} loan(s)',
                  icon: Icons.warning_amber_rounded,
                  color: const Color(0xFFDC2626),
                ),
              ),
              pair(
                QlMetric(
                  label: 'Fully paid loans',
                  value: '${r.completedLoans}',
                  icon: Icons.verified_outlined,
                ),
                QlMetric(
                  label: 'Active borrowers',
                  value: '${r.activeBorrowers}',
                  icon: Icons.people_outline,
                  color: _sky,
                ),
              ),
              const QlSection('What the collections are made of'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _row('Principal recovered', money(r.principalCollected)),
                      _row('Interest income (estimate)', money(r.interest)),
                      const Divider(),
                      _row('Total collections', money(r.collected), bold: true),
                    ],
                  ),
                ),
              ),
              const QlSection('Collection trend'),
              _ChartCard(
                height: 220,
                empty: r.collectedCount == 0,
                emptyText: 'No payments in this period.',
                child: _TrendChart(r),
              ),
              const QlSection('Released vs collected'),
              _ChartCard(
                height: 240,
                empty: !r.hasActivity,
                emptyText: 'No loans or payments in this period.',
                legend: const [('Released', _sky), ('Collected', _green)],
                child: _BarsChart(r),
              ),
              const QlSection('Still to collect, by loan type'),
              _DonutCard(r),
              const QlSection('By loan type'),
              for (final t in loanTypes) _productCard(t, r.byType[t]!),
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 12, 4, 24),
                child: Text(
                  'Released and Collections follow the selected period. '
                  '"Still to collect" and "Overdue" show the situation today. '
                  'Collections do not include renewals or unconfirmed payments. '
                  'Interest income is estimated by splitting each payment '
                  'between principal and interest in the same proportion as '
                  'the loan. It is income received, not net profit.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    final style = TextStyle(fontWeight: bold ? FontWeight.bold : null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }

  Widget _productCard(String type, ProductStats s) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(radius: 6, backgroundColor: typeColor(type)),
                const SizedBox(width: 8),
                Text(type,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 8),
            _row('Released (${s.releasedCount})', money(s.released)),
            _row('Collected', money(s.collected)),
            _row('Still to collect', money(s.outstanding)),
            _row('Active loans', '${s.activeCount}'),
            _row('Overdue loans', '${s.overdueCount}'),
            _row('Fully paid loans', '${s.completedCount}'),
          ],
        ),
      ),
    );
  }
}

// ---------------- Charts ----------------

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.height,
    required this.empty,
    required this.emptyText,
    required this.child,
    this.legend,
  });
  final double height;
  final bool empty;
  final String emptyText;
  final Widget child;
  final List<(String, Color)>? legend;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 20, 16, 12),
        child: empty
            ? SizedBox(
                height: 80, child: Center(child: Text(emptyText)))
            : Column(
                children: [
                  SizedBox(height: height, child: child),
                  if (legend != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 16,
                        children: [
                          for (final (name, color) in legend!)
                            Row(
                              spacing: 6,
                              children: [
                                CircleAvatar(radius: 5, backgroundColor: color),
                                Text(name,
                                    style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

FlTitlesData _titles(Report r) {
  const small = TextStyle(fontSize: 10);
  final step = max(1, (r.buckets.length / 6).ceil());
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 44,
        getTitlesWidget: (v, meta) => Text(compactPeso(v), style: small),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 28,
        interval: 1,
        getTitlesWidget: (v, meta) {
          final i = v.toInt();
          if (v != i.toDouble() ||
              i < 0 ||
              i >= r.buckets.length ||
              i % step != 0) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(r.buckets[i].label, style: small),
          );
        },
      ),
    ),
  );
}

class _TrendChart extends StatelessWidget {
  const _TrendChart(this.r);
  final Report r;

  @override
  Widget build(BuildContext context) {
    final values = [for (final v in r.collectedByBucket) v / 100];
    final top = values.fold<double>(0, max);
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: top == 0 ? 100 : top * 1.2,
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: _titles(r),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < values.length; i++)
                FlSpot(i.toDouble(), values[i]),
            ],
            isCurved: true,
            preventCurveOverShooting: true,
            barWidth: 3,
            color: _green,
            dotData: FlDotData(show: values.length <= 14),
            belowBarData:
                BarAreaData(show: true, color: _green.withValues(alpha: 0.12)),
          ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  money((s.y * 100).round()),
                  const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarsChart extends StatelessWidget {
  const _BarsChart(this.r);
  final Report r;

  @override
  Widget build(BuildContext context) {
    final n = r.buckets.length;
    final w = n > 20 ? 3.0 : 8.0;
    var top = 0.0;
    for (var i = 0; i < n; i++) {
      top = max(top, max(r.releasedByBucket[i], r.collectedByBucket[i]) / 100);
    }
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: top == 0 ? 100 : top * 1.2,
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: _titles(r),
        barGroups: [
          for (var i = 0; i < n; i++)
            BarChartGroupData(
              x: i,
              barsSpace: 2,
              barRods: [
                BarChartRodData(
                    toY: r.releasedByBucket[i] / 100, color: _sky, width: w),
                BarChartRodData(
                    toY: r.collectedByBucket[i] / 100, color: _green, width: w),
              ],
            ),
        ],
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                BarTooltipItem(
              '${rodIndex == 0 ? 'Released' : 'Collected'}\n'
              '${money((rod.toY * 100).round())}',
              const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutCard extends StatelessWidget {
  const _DonutCard(this.r);
  final Report r;

  @override
  Widget build(BuildContext context) {
    final data = r.byType.entries.where((e) => e.value.outstanding > 0).toList();
    final total = data.fold<int>(0, (sum, e) => sum + e.value.outstanding);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: data.isEmpty
            ? const SizedBox(
                height: 80,
                child: Center(child: Text('Nothing left to collect.')))
            : Row(
                children: [
                  SizedBox(
                    height: 150,
                    width: 150,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 40,
                        sections: [
                          for (final e in data)
                            PieChartSectionData(
                              value: e.value.outstanding / 100,
                              color: typeColor(e.key),
                              radius: 30,
                              showTitle: false,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        for (final e in data)
                          Row(
                            children: [
                              CircleAvatar(
                                  radius: 5,
                                  backgroundColor: typeColor(e.key)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${e.key}\n${money(e.value.outstanding)} '
                                  '(${(e.value.outstanding * 100 / total).round()}%)',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}