import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/health_reading.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

class HealthOverviewScreen extends ConsumerStatefulWidget {
  const HealthOverviewScreen({
    super.key,
    this.initialMetric = HealthMetricType.heartRate,
  });

  final HealthMetricType initialMetric;

  @override
  ConsumerState<HealthOverviewScreen> createState() =>
      _HealthOverviewScreenState();
}

class _HealthOverviewScreenState extends ConsumerState<HealthOverviewScreen> {
  late HealthMetricType _selectedMetric = widget.initialMetric;
  int _rangeDays = 30;
  HealthMetricType? _historyFilter;

  IconData _iconFor(HealthMetricType type) => switch (type) {
        HealthMetricType.heartRate => LucideIcons.heartPulse,
        HealthMetricType.bloodPressure => LucideIcons.activity,
        HealthMetricType.weight => LucideIcons.scale,
        HealthMetricType.bloodOxygen => LucideIcons.wind,
        HealthMetricType.temperature => LucideIcons.thermometer,
        HealthMetricType.glucose => LucideIcons.droplets,
      };

  Color _accentFor(HealthMetricType type) => switch (type) {
        HealthMetricType.heartRate => const Color(0xFFE11D48),
        HealthMetricType.bloodPressure => const Color(0xFF0284C7),
        HealthMetricType.weight => const Color(0xFF4F46E5),
        HealthMetricType.bloodOxygen => const Color(0xFF0891B2),
        HealthMetricType.temperature => const Color(0xFFEA580C),
        HealthMetricType.glucose => const Color(0xFFD97706),
      };

  Future<void> _openReadingFormSheet({HealthReading? existing}) async {
    final savedMetric = await showModalBottomSheet<HealthMetricType>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HealthReadingFormSheet(
        initialMetric: existing?.metricType ?? _selectedMetric,
        existing: existing,
      ),
    );
    if (savedMetric != null && mounted) {
      setState(() => _selectedMetric = savedMetric);
    }
  }

  Future<void> _confirmDelete(HealthReading reading) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Delete reading?',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Remove ${reading.metricType.label} (${reading.formattedValue} ${reading.unit}) from your history?',
                  style: Theme.of(sheetCtx).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('confirmDeleteReadingButton'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                  child: const Text('Delete Reading'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed == true) {
      await ref
          .read(healthReadingsControllerProvider.notifier)
          .deleteReading(reading.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final readingsAsync = ref.watch(healthReadingsControllerProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/home');
                          }
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Health Overview',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('addHealthReadingButton'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _openReadingFormSheet(),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: primaryColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            size: 22,
                            color: isDark
                                ? AppColors.darkBackground
                                : Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOffline)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A280A)
                          : AppColors.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      "You're offline. Showing locally cached readings.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.warning : AppColors.warningText,
                      ),
                    ),
                  ),
                Expanded(
                  child: readingsAsync.when(
                    loading: () => ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 4,
                      itemBuilder: (_, _) => Container(
                        height: 92,
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurface
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                      ),
                    ),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 36,
                              color: AppColors.error,
                            ),
                            const SizedBox(height: 10),
                            const Text('Unable to load health readings.'),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: () => ref
                                  .read(healthReadingsControllerProvider.notifier)
                                  .refresh(),
                              child: const Text('Try Again'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (readings) {
                      if (readings.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: isDark
                                      ? const Color(0xFF0E3E3A)
                                      : AppColors.primaryContainer,
                                  child: Icon(
                                    LucideIcons.activity,
                                    size: 28,
                                    color: primaryColor,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'No health readings yet',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Log manual self-reported vitals to visualize personal wellness trends.',
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodySmall
                                      ?.copyWith(color: subtleText),
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  onPressed: () => _openReadingFormSheet(),
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('Add First Reading'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final latestByMetric = <HealthMetricType, HealthReading>{};
                      for (final r in readings) {
                        latestByMetric.putIfAbsent(r.metricType, () => r);
                      }

                      final now = DateTime.now();
                      final cutoff = now.subtract(Duration(days: _rangeDays));
                      final chartSeries = readings
                          .where(
                            (r) =>
                                r.metricType == _selectedMetric &&
                                r.measuredAt.isAfter(cutoff),
                          )
                          .toList()
                        ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));

                      final historyItems = _historyFilter == null
                          ? readings
                          : readings
                              .where((r) => r.metricType == _historyFilter)
                              .toList();

                      return RefreshIndicator(
                        onRefresh: () => ref
                            .read(healthReadingsControllerProvider.notifier)
                            .refresh(),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isTablet = constraints.maxWidth >= 720;

                            return ListView(
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: isDark
                                          ? const [
                                              Color(0xFF0E4D47),
                                              Color(0xFF0A3330),
                                            ]
                                          : const [
                                              AppColors.primary,
                                              Color(0xFF0F6B60),
                                            ],
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'SELF-REPORTED & SAMPLE TRACKING',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${latestByMetric.length} of 6 metrics logged',
                                        style: textTheme.titleLarge?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'For personal tracking only — does not provide clinical diagnosis or medical advice.',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: Colors.white
                                              .withValues(alpha: 0.88),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                _buildMetricTilesGrid(
                                  metrics: HealthMetricType.values,
                                  latestByMetric: latestByMetric,
                                  columns: isTablet ? 3 : 2,
                                  isDark: isDark,
                                  borderColor: borderColor,
                                  surfaceColor: surfaceColor,
                                  subtleText: subtleText,
                                ),
                                const SizedBox(height: 20),
                                _TrendChartCard(
                                  metric: _selectedMetric,
                                  accent: _accentFor(_selectedMetric),
                                  series: chartSeries,
                                  rangeDays: _rangeDays,
                                  onRangeChanged: (days) =>
                                      setState(() => _rangeDays = days),
                                  isDark: isDark,
                                  primaryColor: primaryColor,
                                  borderColor: borderColor,
                                  surfaceColor: surfaceColor,
                                  subtleText: subtleText,
                                ),
                                const SizedBox(height: 22),
                                Text(
                                  'Recent Readings (${historyItems.length})',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 6),
                                        child: ChoiceChip(
                                          label: const Text('All'),
                                          selected: _historyFilter == null,
                                          onSelected: (_) => setState(
                                            () => _historyFilter = null,
                                          ),
                                        ),
                                      ),
                                      for (final m in HealthMetricType.values)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(right: 6),
                                          child: ChoiceChip(
                                            label: Text(m.label),
                                            selected: _historyFilter == m,
                                            onSelected: (_) => setState(
                                              () => _historyFilter =
                                                  _historyFilter == m
                                                      ? null
                                                      : m,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                for (final r in historyItems) ...[
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: surfaceColor,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 19,
                                          backgroundColor:
                                              _accentFor(r.metricType)
                                                  .withValues(alpha: 0.14),
                                          child: Icon(
                                            _iconFor(r.metricType),
                                            size: 18,
                                            color: _accentFor(r.metricType),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${r.metricType.label} • ${r.formattedValue} ${r.unit}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.labelLarge
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Text(
                                                [
                                                  DateFormatters.shortDate(
                                                    r.measuredAt,
                                                  ),
                                                  if (r.measurementContext !=
                                                      null)
                                                    r.measurementContext!,
                                                  'Self-reported',
                                                ].join(' • '),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: subtleText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Edit reading',
                                          onPressed: () =>
                                              _openReadingFormSheet(
                                            existing: r,
                                          ),
                                          icon: const Icon(
                                            LucideIcons.pencil,
                                            size: 17,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Delete reading',
                                          onPressed: () => _confirmDelete(r),
                                          icon: const Icon(
                                            LucideIcons.trash2,
                                            size: 17,
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                              ],
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetricTilesGrid({
    required List<HealthMetricType> metrics,
    required Map<HealthMetricType, HealthReading> latestByMetric,
    required int columns,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color subtleText,
  }) {
    final rows = <Widget>[];
    for (var i = 0; i < metrics.length; i += columns) {
      if (i > 0) rows.add(const SizedBox(height: 10));
      rows.add(
        Row(
          children: [
            for (var c = 0; c < columns; c++) ...[
              if (c > 0) const SizedBox(width: 10),
              if (i + c < metrics.length)
                Expanded(
                  child: _SelectableMetricTile(
                    metric: metrics[i + c],
                    latest: latestByMetric[metrics[i + c]],
                    selected: _selectedMetric == metrics[i + c],
                    icon: _iconFor(metrics[i + c]),
                    accent: _accentFor(metrics[i + c]),
                    isDark: isDark,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    subtleText: subtleText,
                    onTap: () =>
                        setState(() => _selectedMetric = metrics[i + c]),
                  ),
                )
              else
                const Expanded(child: SizedBox.shrink()),
            ],
          ],
        ),
      );
    }
    return Column(children: rows);
  }
}

class _SelectableMetricTile extends StatelessWidget {
  const _SelectableMetricTile({
    required this.metric,
    required this.latest,
    required this.selected,
    required this.icon,
    required this.accent,
    required this.isDark,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onTap,
  });

  final HealthMetricType metric;
  final HealthReading? latest;
  final bool selected;
  final IconData icon;
  final Color accent;
  final bool isDark;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      key: Key('metricTile_${metric.name}'),
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.08) : surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? accent : borderColor,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 17, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    metric.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: subtleText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              latest != null
                  ? '${latest!.formattedValue} ${latest!.unit}'
                  : '-- ${metric.defaultUnit}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              latest != null ? 'Self-reported' : 'Tap to view',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: subtleText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendChartCard extends StatelessWidget {
  const _TrendChartCard({
    required this.metric,
    required this.accent,
    required this.series,
    required this.rangeDays,
    required this.onRangeChanged,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
  });

  final HealthMetricType metric;
  final Color accent;
  final List<HealthReading> series;
  final int rangeDays;
  final ValueChanged<int> onRangeChanged;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final values = series.map((r) => r.value).toList();
    final minVal = values.isEmpty
        ? 0.0
        : values.reduce((a, b) => a < b ? a : b);
    final maxVal = values.isEmpty
        ? 100.0
        : values.reduce((a, b) => a > b ? a : b);
    final avgVal = values.isEmpty
        ? 0.0
        : values.reduce((a, b) => a + b) / values.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${metric.label} Trend',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Last $rangeDays days (${metric.defaultUnit})',
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              for (final days in [7, 30, 90]) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: ChoiceChip(
                    key: Key('rangeChip_$days'),
                    label: Text('${days}D'),
                    selected: rangeDays == days,
                    onSelected: (_) => onRangeChanged(days),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          if (series.isEmpty)
            Container(
              height: 150,
              alignment: Alignment.center,
              child: Text(
                'No ${metric.label.toLowerCase()} entries in the last $rangeDays days.',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
            )
          else
            SizedBox(
              height: 160,
              child: LineChart(
                duration: const Duration(milliseconds: 500),
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: borderColor.withValues(alpha: 0.7),
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: const FlTitlesData(
                    topTitles: AxisTitles(),
                    rightTitles: AxisTitles(),
                    bottomTitles: AxisTitles(),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < series.length; i++)
                          FlSpot(i.toDouble(), series[i].value),
                      ],
                      isCurved: true,
                      color: accent,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: accent.withValues(alpha: 0.14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (series.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    label: 'Min',
                    value: '${minVal.toStringAsFixed(1)} ${metric.defaultUnit}',
                    subtleText: subtleText,
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Average',
                    value: '${avgVal.toStringAsFixed(1)} ${metric.defaultUnit}',
                    subtleText: subtleText,
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Max',
                    value: '${maxVal.toStringAsFixed(1)} ${metric.defaultUnit}',
                    subtleText: subtleText,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.subtleText,
  });

  final String label;
  final String value;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: subtleText, fontSize: 11),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context)
              .textTheme
              .labelMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _HealthReadingFormSheet extends ConsumerStatefulWidget {
  const _HealthReadingFormSheet({
    required this.initialMetric,
    this.existing,
  });

  final HealthMetricType initialMetric;
  final HealthReading? existing;

  @override
  ConsumerState<_HealthReadingFormSheet> createState() =>
      _HealthReadingFormSheetState();
}

class _HealthReadingFormSheetState
    extends ConsumerState<_HealthReadingFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _valueController;
  late final TextEditingController _secondaryController;
  late final TextEditingController _notesController;
  late HealthMetricType _metric = widget.initialMetric;
  late String _glucoseContext =
      widget.existing?.measurementContext ?? 'Fasting';

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _valueController = TextEditingController(
      text: existing != null
          ? (existing.value == existing.value.roundToDouble()
              ? '${existing.value.round()}'
              : existing.value.toStringAsFixed(1))
          : '',
    );
    _secondaryController = TextEditingController(
      text: existing?.secondaryValue != null
          ? '${existing!.secondaryValue!.round()}'
          : '',
    );
    _notesController = TextEditingController(text: existing?.notes ?? '');
  }

  @override
  void dispose() {
    _valueController.dispose();
    _secondaryController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'Add Health Reading' : 'Edit Health Reading',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Self-reported demo entry • For wellness tracking only, not medical diagnosis.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<HealthMetricType>(
                key: const Key('healthReadingMetricDropdown'),
                initialValue: _metric,
                decoration: const InputDecoration(labelText: 'Metric'),
                items: [
                  for (final m in HealthMetricType.values)
                    DropdownMenuItem(
                      value: m,
                      child: Text('${m.label} (${m.defaultUnit})'),
                    ),
                ],
                onChanged: existing != null
                    ? null
                    : (v) {
                        if (v != null) setState(() => _metric = v);
                      },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('healthReadingPrimaryInput'),
                      controller: _valueController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: _metric == HealthMetricType.bloodPressure
                            ? 'Systolic (mmHg)'
                            : 'Value (${_metric.defaultUnit})',
                      ),
                      validator: (v) {
                        final numVal = double.tryParse((v ?? '').trim());
                        if (numVal == null || numVal <= 0) {
                          return 'Enter a valid positive number';
                        }
                        if (_metric == HealthMetricType.bloodOxygen &&
                            (numVal < 50 || numVal > 100)) {
                          return 'Must be 50–100%';
                        }
                        return null;
                      },
                    ),
                  ),
                  if (_metric == HealthMetricType.bloodPressure) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        key: const Key('healthReadingSecondaryInput'),
                        controller: _secondaryController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Diastolic (mmHg)',
                        ),
                        validator: (v) {
                          final numVal = double.tryParse((v ?? '').trim());
                          if (numVal == null || numVal <= 0) {
                            return 'Enter diastolic';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ],
              ),
              if (_metric == HealthMetricType.glucose) ...[
                const SizedBox(height: 12),
                Text(
                  'Measurement Context',
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final option in ['Fasting', 'After Meal', 'Random'])
                      ChoiceChip(
                        label: Text(option),
                        selected: _glucoseContext == option,
                        onSelected: (_) =>
                            setState(() => _glucoseContext = option),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('healthReadingNotesInput'),
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Optional notes',
                  hintText: 'e.g., After 20-min walk',
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('saveHealthReadingButton'),
                onPressed: () async {
                  if (!(_formKey.currentState?.validate() ?? false)) return;
                  final patient = ref.read(authControllerProvider).value;
                  final patientId = patient?.id ?? 'patient-001';
                  final primaryVal = double.parse(_valueController.text.trim());
                  final secondaryVal = _metric == HealthMetricType.bloodPressure
                      ? double.parse(_secondaryController.text.trim())
                      : null;
                  final notes = _notesController.text.trim().isEmpty
                      ? null
                      : _notesController.text.trim();
                  final contextLabel = _metric == HealthMetricType.glucose
                      ? _glucoseContext
                      : existing?.measurementContext;

                  if (existing == null) {
                    await ref
                        .read(healthReadingsControllerProvider.notifier)
                        .addReading(
                          HealthReading(
                            id: 'hr-${DateTime.now().millisecondsSinceEpoch}',
                            patientId: patientId,
                            metricType: _metric,
                            value: primaryVal,
                            secondaryValue: secondaryVal,
                            unit: _metric.defaultUnit,
                            measurementContext: contextLabel,
                            notes: notes,
                            measuredAt: DateTime.now(),
                          ),
                        );
                  } else {
                    await ref
                        .read(healthReadingsControllerProvider.notifier)
                        .updateReading(
                          existing.copyWith(
                            value: primaryVal,
                            secondaryValue: secondaryVal,
                            measurementContext: contextLabel,
                            notes: notes,
                          ),
                        );
                  }
                  if (context.mounted) Navigator.of(context).pop(_metric);
                },
                child: Text(
                  existing == null ? 'Save Reading' : 'Update Reading',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
