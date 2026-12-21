import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/transaction.dart';
import '../services/db_helper.dart';
import '../services/sales_report_pdf_service.dart';
import '../utils/formatters.dart';

enum SalesPeriod { last7Days, last30Days, thisMonth, thisYear, custom }

enum SalesChartType {
  bar('Batang'),
  area('Area'),
  line('Garis'),
  pie('Bulat');

  const SalesChartType(this.label);

  final String label;
}

class SalesReportScreen extends StatefulWidget {
  const SalesReportScreen({super.key});

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen> {
  final TextEditingController _transactionSearchController =
      TextEditingController();
  late Future<List<SaleTransaction>> _transactions;
  SalesPeriod _period = SalesPeriod.last7Days;
  DateTime? _customStart;
  DateTime? _customEnd;
  String _transactionQuery = '';
  SalesChartType _chartType = SalesChartType.bar;
  double _monthlyTarget = 10000000;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _transactions = DBHelper.instance.getTransactions();
    _loadTarget();
  }

  @override
  void dispose() {
    _transactionSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadTarget() async {
    final target = await DBHelper.instance.getMonthlySalesTarget();
    if (mounted) setState(() => _monthlyTarget = target);
  }

  Future<void> _refreshTransactions() async {
    final next = DBHelper.instance.getTransactions();
    setState(() => _transactions = next);
    await next;
  }

  List<SaleTransaction> _filterTransactions(
      List<SaleTransaction> transactions, DateTime start, DateTime end,
      {String? queryOverride}) {
    final firstDay = DateUtils.dateOnly(start);
    final lastDay = DateUtils.dateOnly(end);
    final query = (queryOverride ?? _transactionQuery).trim().toLowerCase();
    return transactions.where((transaction) {
      final date = DateUtils.dateOnly(transaction.date);
      if (date.isBefore(firstDay) || date.isAfter(lastDay)) return false;
      if (query.isEmpty) return true;
      return transaction.id.toLowerCase().contains(query) ||
          transaction.items.any(
            (item) => item.productName.toLowerCase().contains(query),
          );
    }).toList();
  }

  Future<void> _exportReport() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final start = _start;
      final end = _end;
      final query = _transactionQuery;
      final dayCount =
          DateUtils.dateOnly(end).difference(DateUtils.dateOnly(start)).inDays +
              1;
      final periodLabel = _periodLabel;
      final target = _targetForPeriod(dayCount);
      final allTransactions = await _transactions;
      await SalesReportPdfService.export(
        start: start,
        end: end,
        periodLabel: periodLabel,
        searchQuery: query,
        transactions: _filterTransactions(
          allTransactions,
          start,
          end,
          queryOverride: query,
        ),
        target: target,
      );
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengekspor laporan PDF: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _editTarget() async {
    final controller =
        TextEditingController(text: _monthlyTarget.toStringAsFixed(0));
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Target penjualan bulanan'),
        content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Target (Rp)', prefixText: 'Rp ')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () {
                final parsed = double.tryParse(
                    controller.text.replaceAll('.', '').replaceAll(',', '.'));
                if (parsed == null || !parsed.isFinite || parsed <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Target harus lebih besar dari nol.')));
                  return;
                }
                Navigator.pop(context, parsed);
              },
              child: const Text('Simpan')),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    await DBHelper.instance.setMonthlySalesTarget(value);
    if (mounted) setState(() => _monthlyTarget = value);
  }

  Future<void> _chooseCustomPeriod() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 5),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: _customStart ?? today.subtract(const Duration(days: 6)),
        end: _customEnd ?? today,
      ),
    );
    if (range != null && mounted) {
      setState(() {
        _customStart = range.start;
        _customEnd = range.end;
        _period = SalesPeriod.custom;
      });
    }
  }

  DateTime get _start {
    final today = DateUtils.dateOnly(DateTime.now());
    switch (_period) {
      case SalesPeriod.last7Days:
        return today.subtract(const Duration(days: 6));
      case SalesPeriod.last30Days:
        return today.subtract(const Duration(days: 29));
      case SalesPeriod.thisMonth:
        return DateTime(today.year, today.month);
      case SalesPeriod.thisYear:
        return DateTime(today.year);
      case SalesPeriod.custom:
        return _customStart ?? today.subtract(const Duration(days: 6));
    }
  }

  DateTime get _end => _period == SalesPeriod.custom
      ? (_customEnd ?? DateUtils.dateOnly(DateTime.now()))
      : DateUtils.dateOnly(DateTime.now());

  String get _periodLabel {
    switch (_period) {
      case SalesPeriod.last7Days:
        return '7 hari terakhir';
      case SalesPeriod.last30Days:
        return '30 hari terakhir';
      case SalesPeriod.thisMonth:
        return 'Bulan ini';
      case SalesPeriod.thisYear:
        return 'Tahun ini';
      case SalesPeriod.custom:
        return 'Pilih tanggal';
    }
  }

  double _targetForPeriod(int dayCount) {
    if (_period == SalesPeriod.thisMonth) {
      return _monthlyTarget *
          DateTime.now().day /
          DateTime(DateTime.now().year, DateTime.now().month + 1, 0).day;
    }
    return _monthlyTarget * dayCount / 30;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Laporan Penjualan'),
          actions: [
            IconButton(
              tooltip: 'Muat ulang laporan',
              onPressed: _refreshTransactions,
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'Ekspor laporan PDF',
              onPressed: _isExporting ? null : _exportReport,
              icon: _isExporting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf_outlined),
            ),
          ],
        ),
        body: FutureBuilder<List<SaleTransaction>>(
          future: _transactions,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: Text('Gagal memuat laporan: ${snapshot.error}'));
            }
            final all = snapshot.data ?? [];
            final start = _start;
            final end = _end;
            final selected = _filterTransactions(all, start, end);
            final previousStart = start
                .subtract(Duration(days: end.difference(start).inDays + 1));
            final previousEnd = start.subtract(const Duration(microseconds: 1));
            final previous =
                _filterTransactions(all, previousStart, previousEnd);
            final revenue = selected.fold<double>(0, (sum, t) => sum + t.total);
            final platformFees =
                selected.fold<double>(0, (sum, t) => sum + t.platformFee);
            final netRevenue =
                selected.fold<double>(0, (sum, t) => sum + t.netTotal);
            final hasCompleteCost = selected.isNotEmpty &&
                selected.every((transaction) => transaction.costTotal != null);
            final costTotal = hasCompleteCost
                ? selected.fold<double>(
                    0, (sum, transaction) => sum + transaction.costTotal!)
                : null;
            final estimatedProfit =
                costTotal == null ? null : netRevenue - costTotal;
            final marginPercentage = estimatedProfit == null || netRevenue <= 0
                ? null
                : estimatedProfit / netRevenue * 100;
            final priorRevenue =
                previous.fold<double>(0, (sum, t) => sum + t.total);
            final units = selected.fold<int>(
                0,
                (sum, t) =>
                    sum + t.items.fold<int>(0, (qty, item) => qty + item.qty));
            final dayCount = DateUtils.dateOnly(end)
                    .difference(DateUtils.dateOnly(start))
                    .inDays +
                1;
            final target = _targetForPeriod(dayCount);
            final ratio = target <= 0 ? 0.0 : revenue / target;
            final buckets = _makeBuckets(selected, start, dayCount);
            final topProducts = _topProducts(selected);

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(children: [
                  Expanded(
                      child: DropdownButtonFormField<SalesPeriod>(
                    initialValue: _period,
                    decoration: const InputDecoration(
                        labelText: 'Periode',
                        border: OutlineInputBorder(),
                        isDense: true),
                    items: const [
                      DropdownMenuItem(
                          value: SalesPeriod.last7Days,
                          child: Text('7 hari terakhir')),
                      DropdownMenuItem(
                          value: SalesPeriod.last30Days,
                          child: Text('30 hari terakhir')),
                      DropdownMenuItem(
                          value: SalesPeriod.thisMonth,
                          child: Text('Bulan ini')),
                      DropdownMenuItem(
                          value: SalesPeriod.thisYear,
                          child: Text('Tahun ini')),
                      DropdownMenuItem(
                          value: SalesPeriod.custom,
                          child: Text('Rentang tanggal…')),
                    ],
                    onChanged: (value) {
                      if (value == SalesPeriod.custom) {
                        _chooseCustomPeriod();
                      } else if (value != null) {
                        setState(() => _period = value);
                      }
                    },
                  )),
                  const SizedBox(width: 10),
                  IconButton.filledTonal(
                      onPressed: _editTarget,
                      tooltip: 'Atur target bulanan',
                      icon: const Icon(Icons.flag_outlined)),
                ]),
                const SizedBox(height: 8),
                Text('${formatDate(start)} — ${formatDate(_end)}',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                TextField(
                  controller: _transactionSearchController,
                  onChanged: (value) =>
                      setState(() => _transactionQuery = value),
                  decoration: InputDecoration(
                    labelText: 'Filter transaksi pada laporan',
                    hintText: 'Cari ID transaksi atau nama produk',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _transactionQuery.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus filter',
                            onPressed: () {
                              _transactionSearchController.clear();
                              setState(() => _transactionQuery = '');
                            },
                            icon: const Icon(Icons.clear),
                          ),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: _MetricCard(
                          label: 'Omzet',
                          value: formatCurrency(revenue),
                          icon: Icons.payments_outlined)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _MetricCard(
                          label: 'Transaksi',
                          value: '${selected.length}',
                          icon: Icons.receipt_long_outlined)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _MetricCard(
                          label: 'Unit terjual',
                          value: '$units',
                          icon: Icons.shopping_bag_outlined)),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                      child: _MetricCard(
                          label: 'Komisi platform',
                          value: formatCurrency(platformFees),
                          icon: Icons.percent_outlined)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _MetricCard(
                          label: 'Pendapatan bersih',
                          value: formatCurrency(netRevenue),
                          icon: Icons.account_balance_wallet_outlined)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                      child: _MetricCard(
                          label: 'Total HPP',
                          value: selected.isEmpty
                              ? '—'
                              : costTotal == null
                                  ? 'Belum lengkap'
                                  : formatCurrency(costTotal),
                          icon: Icons.inventory_2_outlined)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _MetricCard(
                          label: 'Laba • Margin',
                          value: selected.isEmpty
                              ? '—'
                              : estimatedProfit == null
                                  ? 'Tidak tersedia'
                                  : '${formatCurrency(estimatedProfit)} • ${marginPercentage?.toStringAsFixed(1) ?? '—'}%',
                          icon: Icons.trending_up)),
                ]),
                if (costTotal == null && selected.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Margin belum lengkap karena sebagian transaksi tidak memiliki HPP tersimpan.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 16),
                Card(
                    child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tren penjualan • $_periodLabel',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 12),
                        Text(
                          'Jenis grafik',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: SalesChartType.values
                              .map(
                                (type) => ChoiceChip(
                                  label: Text(type.label),
                                  selected: _chartType == type,
                                  onSelected: (selected) {
                                    if (selected) {
                                      setState(() => _chartType = type);
                                    }
                                  },
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: _chartType == SalesChartType.pie ? 250 : 220,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 450),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                              opacity: animation,
                              child: ScaleTransition(
                                scale: Tween<double>(begin: 0.96, end: 1)
                                    .animate(animation),
                                child: child,
                              ),
                            ),
                            child: _SalesChart(
                              key: ValueKey(_chartType),
                              buckets: buckets,
                              type: _chartType,
                            ),
                          ),
                        ),
                      ]),
                )),
                const SizedBox(height: 12),
                Card(
                    child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text('Pencapaian target',
                                  style:
                                      Theme.of(context).textTheme.titleMedium)),
                          Text('${(ratio * 100).toStringAsFixed(0)}%')
                        ]),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                            value: ratio.clamp(0.0, 1.0).toDouble(),
                            minHeight: 9),
                        const SizedBox(height: 8),
                        Text(
                            '${formatCurrency(revenue)} dari target periode ${formatCurrency(target)}'),
                        Text(
                            'Target bulanan: ${formatCurrency(_monthlyTarget)}',
                            style: Theme.of(context).textTheme.bodySmall),
                      ]),
                )),
                const SizedBox(height: 12),
                _StrategyCard(
                    ratio: ratio,
                    revenue: revenue,
                    priorRevenue: priorRevenue,
                    topProducts: topProducts),
                const SizedBox(height: 16),
                Text(
                  'Transaksi pada laporan (${selected.length})',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (selected.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                          'Tidak ada transaksi yang cocok dengan filter ini.'),
                    ),
                  )
                else
                  ...selected.map(
                    (transaction) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ExpansionTile(
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                formatDate(transaction.date),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              formatCurrency(transaction.total),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          'ID: ${transaction.id} • ${transaction.salesChannel.label} • ${transaction.items.length} jenis produk',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        children: [
                          ListTile(
                            dense: true,
                            title: const Text('Omzet'),
                            trailing: Text(formatCurrency(transaction.total)),
                          ),
                          ListTile(
                            dense: true,
                            title: const Text('Komisi platform'),
                            trailing:
                                Text(formatCurrency(transaction.platformFee)),
                          ),
                          ListTile(
                            dense: true,
                            title: const Text('Pendapatan bersih'),
                            trailing:
                                Text(formatCurrency(transaction.netTotal)),
                          ),
                          ListTile(
                            dense: true,
                            title: const Text('Laba • Margin'),
                            subtitle: transaction.estimatedProfit == null
                                ? const Text('HPP transaksi belum tersedia')
                                : null,
                            trailing: transaction.marginPercentage == null
                                ? Text(
                                    transaction.estimatedProfit == null
                                        ? '—'
                                        : '${formatCurrency(transaction.estimatedProfit!)} • —',
                                  )
                                : Text(
                                    '${formatCurrency(transaction.estimatedProfit!)} • ${transaction.marginPercentage!.toStringAsFixed(1)}%',
                                  ),
                          ),
                          ...transaction.items.map(
                            (item) => ListTile(
                              dense: true,
                              title: Text(item.productName),
                              subtitle: Text(
                                '${item.qty} x ${formatCurrency(item.price)}',
                              ),
                              trailing: Text(formatCurrency(item.subtotal)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );

  List<_SalesBucket> _makeBuckets(
      List<SaleTransaction> transactions, DateTime start, int dayCount) {
    final bucketCount = _period == SalesPeriod.thisYear
        ? DateTime.now().month
        : dayCount <= 31
            ? dayCount
            : 12;
    final sums = List<double>.filled(bucketCount, 0);
    final labels = List<String>.generate(bucketCount, (index) {
      if (_period == SalesPeriod.thisYear) return _monthLabel(index + 1);
      final bucketStart =
          start.add(Duration(days: (index * dayCount / bucketCount).floor()));
      return '${bucketStart.day}/${bucketStart.month}';
    });
    for (final transaction in transactions) {
      final day = DateUtils.dateOnly(transaction.date).difference(start).inDays;
      if (day < 0 || day >= dayCount) continue;
      final index = _period == SalesPeriod.thisYear
          ? transaction.date.month - 1
          : math
              .min(bucketCount - 1, (day * bucketCount / dayCount).floor())
              .toInt();
      sums[index] += transaction.total;
    }
    return List.generate(
        bucketCount, (index) => _SalesBucket(labels[index], sums[index]));
  }

  String _monthLabel(int month) => const [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
        'Des'
      ][month - 1];

  List<String> _topProducts(List<SaleTransaction> transactions) {
    final counts = <String, int>{};
    for (final transaction in transactions) {
      for (final item in transaction.items) {
        counts.update(item.productName, (value) => value + item.qty,
            ifAbsent: () => item.qty);
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted
        .take(3)
        .map((entry) => '${entry.key} (${entry.value} unit)')
        .toList();
  }
}

class _SalesBucket {
  final String label;
  final double value;
  const _SalesBucket(this.label, this.value);
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _MetricCard(
      {required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) => ShadCard(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
}

class _SalesChart extends StatelessWidget {
  final List<_SalesBucket> buckets;
  final SalesChartType type;

  const _SalesChart({
    super.key,
    required this.buckets,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = buckets.fold<double>(
        0, (value, bucket) => math.max(value, bucket.value).toDouble());
    final maxY = maxValue == 0 ? 100.0 : maxValue * 1.2;
    final labelEvery = (buckets.length / 6).ceil().clamp(1, buckets.length);
    final theme = Theme.of(context);
    final titles = _titles(context, buckets, labelEvery);

    if (type == SalesChartType.bar) {
      return BarChart(
        BarChartData(
          maxY: maxY,
          barGroups: List.generate(
            buckets.length,
            (index) => BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: buckets[index].value,
                  color: theme.colorScheme.primary,
                  width: buckets.length > 20 ? 5 : 12,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
          ),
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          titlesData: titles,
        ),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    }

    if (type == SalesChartType.line || type == SalesChartType.area) {
      return LineChart(
        LineChartData(
          minY: 0,
          maxY: maxY,
          lineBarsData: [
            LineChartBarData(
              spots: List.generate(
                buckets.length,
                (index) => FlSpot(index.toDouble(), buckets[index].value),
              ),
              isCurved: true,
              color: theme.colorScheme.primary,
              barWidth: 3,
              dotData: FlDotData(show: buckets.length <= 31),
              belowBarData: BarAreaData(
                show: type == SalesChartType.area,
                color: theme.colorScheme.primary.withValues(alpha: 0.16),
              ),
            ),
          ],
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          titlesData: titles,
        ),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    }

    return _buildPieChart(context);
  }

  Widget _buildPieChart(BuildContext context) {
    final visibleBuckets =
        buckets.indexed.where((entry) => entry.$2.value > 0).toList();
    if (visibleBuckets.isEmpty) {
      return const Center(child: Text('Belum ada penjualan pada periode ini'));
    }

    const colors = [
      Color(0xFF176B58),
      Color(0xFF2C6FB2),
      Color(0xFFAB453B),
      Color(0xFF7450A3),
      Color(0xFF8A6510),
      Color(0xFF1F7278),
      Color(0xFFB24C1E),
      Color(0xFF486A27),
    ];
    final total =
        visibleBuckets.fold<double>(0, (sum, entry) => sum + entry.$2.value);
    final theme = Theme.of(context);
    Color bucketColor(int index) => colors[index % colors.length];

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  centerSpaceRadius: 38,
                  sectionsSpace: 2,
                  sections: visibleBuckets.map((entry) {
                    final share = entry.$2.value / total;
                    return PieChartSectionData(
                      value: entry.$2.value,
                      color: bucketColor(entry.$1),
                      radius: 74,
                      title: share >= 0.08 ? '${(share * 100).round()}%' : '',
                      titleStyle: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    );
                  }).toList(),
                ),
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeInOutCubic,
              ),
              IgnorePointer(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Total',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      _compactCurrency(total),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: ListView.builder(
            itemCount: visibleBuckets.length,
            itemBuilder: (context, index) {
              final entry = visibleBuckets[index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: bucketColor(entry.$1),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.$2.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            formatCurrency(entry.$2.value),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  FlTitlesData _titles(
    BuildContext context,
    List<_SalesBucket> buckets,
    int labelEvery,
  ) {
    final labelColor = Theme.of(context).colorScheme.onSurface;
    final labelStyle = TextStyle(
      color: labelColor,
      fontSize: 10,
      fontWeight: FontWeight.w500,
    );

    return FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 52,
          getTitlesWidget: (value, meta) => SideTitleWidget(
            meta: meta,
            child: Text(_compactCurrency(value), style: labelStyle),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 30,
          getTitlesWidget: (value, meta) {
            final index = value.toInt();
            if (index < 0 ||
                index >= buckets.length ||
                (index % labelEvery != 0 && index != buckets.length - 1)) {
              return const SizedBox.shrink();
            }
            return SideTitleWidget(
              meta: meta,
              child: Text(buckets[index].label, style: labelStyle),
            );
          },
        ),
      ),
    );
  }

  static String _compactCurrency(double value) => value >= 1000000
      ? 'Rp${(value / 1000000).toStringAsFixed(0)}jt'
      : value >= 1000
          ? 'Rp${(value / 1000).toStringAsFixed(0)}rb'
          : value.toStringAsFixed(0);
}

class _StrategyCard extends StatelessWidget {
  final double ratio;
  final double revenue;
  final double priorRevenue;
  final List<String> topProducts;
  const _StrategyCard(
      {required this.ratio,
      required this.revenue,
      required this.priorRevenue,
      required this.topProducts});

  @override
  Widget build(BuildContext context) {
    final String heading;
    final List<String> actions;
    if (revenue == 0) {
      heading = 'Belum ada penjualan pada periode ini';
      actions = [
        'Pastikan produk dan harga sudah tercatat dengan benar.',
        'Tampilkan produk unggulan di area yang mudah terlihat dan mulai catat setiap transaksi.'
      ];
    } else if (ratio >= 1) {
      heading = 'Target tercapai — jaga momentum';
      actions = [
        'Pastikan stok produk terlaris tetap tersedia dan tawarkan produk pelengkap.',
        'Pertahankan promosi yang efektif; evaluasi margin sebelum memperluas diskon.'
      ];
    } else if (ratio >= 0.75) {
      heading = 'Mendekati target';
      actions = [
        'Fokuskan penawaran pada produk terlaris untuk menutup selisih target.',
        'Coba paket bundel produk pelengkap dan tawarkan saat checkout.'
      ];
    } else if (ratio >= 0.4) {
      heading = 'Penjualan perlu didorong';
      actions = [
        'Periksa produk yang sering habis dan pindahkan stok ke produk dengan permintaan tertinggi.',
        'Promosikan produk terlaris dengan bundel bernilai tambah, bukan diskon menyeluruh.'
      ];
    } else {
      heading = 'Pencapaian masih jauh dari target';
      actions = [
        'Tinjau harga, ketersediaan stok, dan visibilitas produk yang paling lambat terjual.',
        'Jalankan promosi singkat pada produk berstok cukup lalu pantau hasilnya setiap minggu.'
      ];
    }
    if (priorRevenue > 0 && revenue < priorRevenue * 0.9) {
      actions.add(
          'Penjualan turun dibanding periode sebelumnya; cek perubahan stok dan ulangi promosi yang sebelumnya menghasilkan transaksi.');
    }
    if (topProducts.isNotEmpty) {
      actions.add(
          'Produk terlaris periode ini: ${topProducts.join(', ')}. Prioritaskan ketersediaan stok dan rekomendasikan produk pelengkap.');
    }

    return Card(
        child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Strategi peningkatan penjualan',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(heading, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...actions.map((action) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [const Text('•  '), Expanded(child: Text(action))]))),
      ]),
    ));
  }
}
