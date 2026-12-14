import 'dart:math' as math;
import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';

enum ChartPeriod { daily, weekly, monthly, yearly }

enum TrendState { increased, decreased, same }

class _PeriodBucket {
  final String label;
  final double netCts;
  final double netAmt;
  TrendState trend = TrendState.same;
  double changePct = 0.0;

  _PeriodBucket({
    required this.label,
    required this.netCts,
    required this.netAmt,
  });
}

class AnalyticsScreen extends StatefulWidget {
  final AppState appState;
  const AnalyticsScreen({super.key, required this.appState});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  ChartPeriod _period = ChartPeriod.daily;
  String? _selectedCategoryId; // null = All Tables
  bool _showAmount = true; // true = Amt, false = Cts
  int? _selectedBucketIndex;

  List<_PeriodBucket> _buildBuckets(AppState state) {
    final now = DateTime.now();
    final List<({String label, DateTime start, DateTime end})> ranges = [];

    switch (_period) {
      case ChartPeriod.daily:
        for (int i = 6; i >= 0; i--) {
          final d = DateTime(now.year, now.month, now.day)
              .subtract(Duration(days: i));
          ranges.add((
            label: intl.DateFormat('dd MMM').format(d),
            start: d,
            end: d.add(const Duration(days: 1)),
          ));
        }
        break;
      case ChartPeriod.weekly:
        final monday = DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: now.weekday - 1));
        for (int i = 5; i >= 0; i--) {
          final start = monday.subtract(Duration(days: i * 7));
          ranges.add((
            label: intl.DateFormat('dd/MM').format(start),
            start: start,
            end: start.add(const Duration(days: 7)),
          ));
        }
        break;
      case ChartPeriod.monthly:
        for (int i = 5; i >= 0; i--) {
          final m = DateTime(now.year, now.month - i, 1);
          final nextM = DateTime(m.year, m.month + 1, 1);
          ranges.add((
            label: intl.DateFormat('MMM yy').format(m),
            start: m,
            end: nextM,
          ));
        }
        break;
      case ChartPeriod.yearly:
        for (int i = 3; i >= 0; i--) {
          final y = DateTime(now.year - i, 1, 1);
          final nextY = DateTime(y.year + 1, 1, 1);
          ranges.add((
            label: '${y.year}',
            start: y,
            end: nextY,
          ));
        }
        break;
    }

    final relevantHistory = state.history.where((h) {
      if (h.isUndone) return false;
      if (_selectedCategoryId != null && h.categoryId != _selectedCategoryId) {
        return false;
      }
      return h.action == HistoryAction.entry ||
          h.action == HistoryAction.update ||
          h.action == HistoryAction.add ||
          h.action == HistoryAction.remove ||
          h.action == HistoryAction.rowDelete ||
          h.action == HistoryAction.categoryDelete;
    }).toList();

    final buckets = ranges.map((r) {
      double cts = 0.0;
      double amt = 0.0;
      for (final h in relevantHistory) {
        if (!h.timestamp.isBefore(r.start) && h.timestamp.isBefore(r.end)) {
          if (h.action == HistoryAction.update) {
            cts += h.cts - (h.oldCts ?? 0.0);
            amt += h.amt - (h.oldAmt ?? 0.0);
          } else if (h.action == HistoryAction.rowDelete ||
              h.action == HistoryAction.categoryDelete) {
            cts -= h.cts;
            amt -= h.amt;
          } else {
            cts += h.cts;
            amt += h.amt;
          }
        }
      }
      return _PeriodBucket(label: r.label, netCts: cts, netAmt: amt);
    }).toList();

    // Compute 3-color trend vs previous period
    for (int i = 0; i < buckets.length; i++) {
      final curr = _showAmount ? buckets[i].netAmt : buckets[i].netCts;
      if (i == 0) {
        if (curr > 0) {
          buckets[i].trend = TrendState.increased;
        } else if (curr < 0) {
          buckets[i].trend = TrendState.decreased;
        } else {
          buckets[i].trend = TrendState.same;
        }
        buckets[i].changePct = 0.0;
      } else {
        final prev =
            _showAmount ? buckets[i - 1].netAmt : buckets[i - 1].netCts;
        final diff = curr - prev;
        if (diff.abs() < 1e-6) {
          buckets[i].trend = TrendState.same;
          buckets[i].changePct = 0.0;
        } else if (diff > 0) {
          buckets[i].trend = TrendState.increased;
          buckets[i].changePct = prev.abs() < 1e-6 ? 100.0 : (diff / prev.abs()) * 100;
        } else {
          buckets[i].trend = TrendState.decreased;
          buckets[i].changePct = prev.abs() < 1e-6 ? -100.0 : (diff / prev.abs()) * 100;
        }
      }
    }

    return buckets;
  }

  Color _trendColor(TrendState t) {
    switch (t) {
      case TrendState.increased:
        return Colors.green.shade600;
      case TrendState.decreased:
        return Colors.red.shade600;
      case TrendState.same:
        return Colors.orange.shade600;
    }
  }

  String _trendLabel(TrendState t) {
    switch (t) {
      case TrendState.increased:
        return 'Increased';
      case TrendState.decreased:
        return 'Decreased';
      case TrendState.same:
        return 'No Change';
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final settings = state.settings;
    final fs = settings.fontSize;
    final theme = Theme.of(context);

    if (_selectedCategoryId != null &&
        !state.categories.any((c) => c.id == _selectedCategoryId)) {
      _selectedCategoryId = null;
    }

    var buckets = _buildBuckets(state);
    var hasChartData = buckets
        .any((b) => b.netCts.abs() > 1e-9 || b.netAmt.abs() > 1e-9);
    var usingLiveFallback = false;

    if (!hasChartData && buckets.isNotEmpty) {
      final liveCts = _selectedCategoryId == null
          ? state.grandTotalCts
          : (state.categories
                  .where((c) => c.id == _selectedCategoryId)
                  .firstOrNull
                  ?.totalCts ??
              0.0);
      final liveAmt = _selectedCategoryId == null
          ? state.grandTotalAmt
          : (state.categories
                  .where((c) => c.id == _selectedCategoryId)
                  .firstOrNull
                  ?.totalAmt ??
              0.0);
      if (liveCts.abs() > 1e-9 || liveAmt.abs() > 1e-9) {
        usingLiveFallback = true;
        hasChartData = true;
        final last = buckets.last;
        buckets[buckets.length - 1] = _PeriodBucket(
          label: last.label,
          netCts: liveCts,
          netAmt: liveAmt,
        )..trend = liveAmt >= 0 ? TrendState.increased : TrendState.decreased;
      }
    }

    if (_selectedBucketIndex != null &&
        _selectedBucketIndex! >= buckets.length) {
      _selectedBucketIndex = null;
    }
    final latest = (hasChartData && buckets.isNotEmpty) ? buckets.last : null;
    final grandCts = state.grandTotalCts;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // 1. Period Selector (Daily / Weekly / Monthly / Yearly)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<ChartPeriod>(
            style: SegmentedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              textStyle: TextStyle(fontSize: (fs - 2).clamp(10.0, 15.0)),
            ),
            segments: const [
              ButtonSegment(value: ChartPeriod.daily, label: Text('Daily')),
              ButtonSegment(value: ChartPeriod.weekly, label: Text('Weekly')),
              ButtonSegment(value: ChartPeriod.monthly, label: Text('Monthly')),
              ButtonSegment(value: ChartPeriod.yearly, label: Text('Yearly')),
            ],
            selected: {_period},
            onSelectionChanged: (v) => setState(() => _period = v.first),
          ),
        ),
        const SizedBox(height: 10),

        // 2. Table Filter Chips + Metric Toggle
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: Text('All Tables',
                          style: TextStyle(fontSize: fs - 2)),
                      selected: _selectedCategoryId == null,
                      onSelected: (_) =>
                          setState(() => _selectedCategoryId = null),
                    ),
                    const SizedBox(width: 6),
                    ...state.categories.map((c) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text(c.name,
                                style: TextStyle(fontSize: fs - 2)),
                            selected: _selectedCategoryId == c.id,
                            onSelected: (_) =>
                                setState(() => _selectedCategoryId = c.id),
                          ),
                        )),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text(_showAmount ? settings.currencySymbol : 'Cts',
                  style: TextStyle(
                      fontSize: fs - 2, fontWeight: FontWeight.bold)),
              selected: true,
              onSelected: (_) => setState(() => _showAmount = !_showAmount),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 3. 3-Color Legend & Latest Trend Banner
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Progress Chart (${_showAmount ? 'Amount' : 'Carats'})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: fs, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (latest != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _trendColor(latest.trend)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_trendLabel(latest.trend)} (${latest.changePct >= 0 ? '+' : ''}${latest.changePct.toStringAsFixed(1)}%)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: (fs - 2).clamp(10.0, 15.0),
                              fontWeight: FontWeight.bold,
                              color: _trendColor(latest.trend),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _legendDot(Colors.green.shade600, 'Increased', fs),
                    _legendDot(Colors.red.shade600, 'Decreased', fs),
                    _legendDot(Colors.orange.shade600, 'Same / Neutral', fs),
                  ],
                ),
                const SizedBox(height: 14),
                if (!hasChartData)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 28),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.bar_chart_rounded,
                          size: 40,
                          color: theme.hintColor,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No Progress Data Yet',
                          style: TextStyle(
                            fontSize: fs,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Add or update lot entries in your Excel Sheet to track Daily, Weekly, Monthly, and Yearly progress.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: (fs - 2).clamp(11.0, 15.0),
                            color: theme.hintColor,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (usingLiveFallback)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Showing current live total (history log is empty)',
                        style: TextStyle(
                          fontSize: (fs - 2).clamp(10.0, 14.0),
                          color: theme.colorScheme.primary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  SizedBox(
                    height: 200,
                    width: double.infinity,
                    child: LayoutBuilder(
                      builder: (ctx, constraints) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) {
                          final slotW = constraints.maxWidth / buckets.length;
                          final idx = (details.localPosition.dx / slotW)
                              .floor()
                              .clamp(0, buckets.length - 1);
                          setState(() {
                            _selectedBucketIndex =
                                _selectedBucketIndex == idx ? null : idx;
                          });
                        },
                        child: CustomPaint(
                          painter: _ProgressBarChartPainter(
                            buckets: buckets,
                            showAmount: _showAmount,
                            settings: settings,
                            textColor: theme.textTheme.bodyMedium?.color ??
                                Colors.black87,
                            gridColor: theme.dividerColor,
                            colorForTrend: _trendColor,
                            selectedIndex: _selectedBucketIndex,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_selectedBucketIndex != null &&
                      _selectedBucketIndex! < buckets.length) ...[
                    const SizedBox(height: 10),
                    Builder(builder: (_) {
                      final b = buckets[_selectedBucketIndex!];
                      final tColor = _trendColor(b.trend);
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: tColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: tColor.withValues(alpha: 0.45)),
                        ),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              '${b.label} (${_trendLabel(b.trend)})',
                              style: TextStyle(
                                fontSize: fs - 1,
                                fontWeight: FontWeight.bold,
                                color: tColor,
                              ),
                            ),
                            Text(
                              '${AppFormatters.formatCts(b.netCts, settings)} Cts  •  ${AppFormatters.formatAmt(b.netAmt, settings)}',
                              style: TextStyle(
                                fontSize: fs - 1,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ],
            ),
          ),
        ),
        if (grandCts.abs() > 1e-9) ...[
          const SizedBox(height: 12),
          _buildDonutShareCard(state, settings, theme, fs, grandCts),
        ],
        const SizedBox(height: 12),

        // 4. Table-Wise Breakdown Cards
        Text(
          'Table-Wise Status',
          style: TextStyle(fontSize: fs + 1, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...state.categories.map((cat) {
          final share = grandCts == 0 ? 0.0 : (cat.totalCts / grandCts);
          // Compare table's lot3 (+) vs lot4 (-) net direction, or active Lot 1/2 stock
          final netPlus = cat.sumLotCts(3);
          final netMinus = cat.sumLotCts(4).abs();
          final TrendState catTrend;
          final String statusText;
          if (netPlus > netMinus) {
            catTrend = TrendState.increased;
            statusText = '+Add > -Rem';
          } else if (netMinus > netPlus) {
            catTrend = TrendState.decreased;
            statusText = '-Rem > +Add';
          } else if (cat.totalCts > 1e-9) {
            catTrend = TrendState.increased;
            statusText = 'Active';
          } else if (cat.totalCts < -1e-9) {
            catTrend = TrendState.decreased;
            statusText = 'Negative';
          } else {
            catTrend = TrendState.same;
            statusText = 'Empty';
          }
          final tColor = _trendColor(catTrend);

          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: tColor.withValues(alpha: 0.14),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      cat.name,
                      style: TextStyle(
                        fontSize: fs - 2,
                        fontWeight: FontWeight.bold,
                        color: tColor,
                      ),
                    ),
                  ),
                ),
              ),
              title: Text(
                '${AppFormatters.formatCts(cat.totalCts, settings)} Cts  •  ${AppFormatters.formatPercent(share)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Avg: ${AppFormatters.formatRate(cat.avgRs, settings)}  |  Rows: ${cat.rows.length}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: fs - 2),
              ),
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    AppFormatters.formatAmt(cat.totalAmt, settings),
                    style: TextStyle(
                      fontSize: (fs - 1).clamp(11.0, 18.0),
                      fontWeight: FontWeight.bold,
                      color: tColor,
                    ),
                  ),
                  Text(
                    statusText,
                    style: TextStyle(
                      fontSize: (fs - 3).clamp(10.0, 14.0),
                      fontWeight: FontWeight.w600,
                      color: tColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDonutShareCard(
    AppState state,
    AppSettings settings,
    ThemeData theme,
    double fs,
    double grandCts,
  ) {
    final palette = [
      theme.colorScheme.primary,
      Colors.teal.shade600,
      Colors.amber.shade700,
      Colors.indigo.shade500,
      Colors.deepOrange.shade500,
      Colors.purple.shade500,
    ];
    final nonZeroCats =
        state.categories.where((c) => c.totalCts > 1e-9).toList();
    if (nonZeroCats.isEmpty) return const SizedBox.shrink();
    final positiveTotalCts =
        nonZeroCats.fold(0.0, (sum, c) => sum + c.totalCts);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Size % Share (Carats)',
              style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 116,
                  height: 116,
                  child: CustomPaint(
                    painter: _SizeShareDonutPainter(
                      values: nonZeroCats.map((c) => c.totalCts).toList(),
                      colors: [
                        for (int i = 0; i < nonZeroCats.length; i++)
                          palette[i % palette.length],
                      ],
                      centerLabel:
                          '${AppFormatters.formatCts(positiveTotalCts, settings)}\nCts',
                      textColor:
                          theme.textTheme.bodyMedium?.color ?? Colors.black87,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < nonZeroCats.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: palette[i % palette.length],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  nonZeroCats[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: fs - 1,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${AppFormatters.formatCts(nonZeroCats[i].totalCts, settings)} (${AppFormatters.formatPercent(nonZeroCats[i].totalCts / positiveTotalCts)})',
                                style: TextStyle(
                                  fontSize: (fs - 2).clamp(10.0, 14.0),
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label, double fs) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: fs - 2)),
      ],
    );
  }
}

class _ProgressBarChartPainter extends CustomPainter {
  final List<_PeriodBucket> buckets;
  final bool showAmount;
  final AppSettings settings;
  final Color textColor;
  final Color gridColor;
  final Color Function(TrendState) colorForTrend;
  final int? selectedIndex;

  _ProgressBarChartPainter({
    required this.buckets,
    required this.showAmount,
    required this.settings,
    required this.textColor,
    required this.gridColor,
    required this.colorForTrend,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    const topPad = 22.0;
    const bottomPad = 24.0;
    final chartH = size.height - topPad - bottomPad;
    final baseLineY = topPad + chartH;

    double maxAbs = 0.0;
    for (final b in buckets) {
      final v = (showAmount ? b.netAmt : b.netCts).abs();
      if (v > maxAbs) maxAbs = v;
    }
    if (maxAbs < 1e-6) maxAbs = 1.0;

    // Horizontal grid lines
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    for (int g = 0; g <= 3; g++) {
      final y = topPad + (chartH / 3) * g;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slotW = size.width / buckets.length;
    final barW = math.min(28.0, slotW * 0.52);

    for (int i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      final val = showAmount ? b.netAmt : b.netCts;
      final isNeg = val < 0;
      final ratio = (val.abs() / maxAbs).clamp(0.0, 1.0);
      final barH = math.max(4.0, ratio * chartH);
      final left = (i * slotW) + (slotW - barW) / 2;
      final top = baseLineY - barH;
      final barColor = isNeg ? Colors.red.shade600 : colorForTrend(b.trend);

      final barPaint = Paint()
        ..color = barColor
        ..style = PaintingStyle.fill;

      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, top, barW, barH),
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        ),
        barPaint,
      );
      if (selectedIndex == i) {
        final highlightPaint = Paint()
          ..color = textColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(left - 1, top - 1, barW + 2, barH + 2),
            topLeft: const Radius.circular(6),
            topRight: const Radius.circular(6),
          ),
          highlightPaint,
        );
      }

      // Value label above bar (single line, no wrapping)
      final valText = val == 0
          ? '0'
          : (showAmount
              ? _compactNum(val, settings.currencySymbol)
              : val.toStringAsFixed(1));
      final valPainter = TextPainter(
        text: TextSpan(
          text: valText,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.bold,
            color: barColor,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotW);
      valPainter.paint(
        canvas,
        Offset(
          (i * slotW) + (slotW - valPainter.width) / 2,
          math.max(0, top - 14),
        ),
      );

      // Period label below bar (single line, no wrapping)
      final lblPainter = TextPainter(
        text: TextSpan(
          text: b.label,
          style: TextStyle(fontSize: 10, color: textColor),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotW);
      lblPainter.paint(
        canvas,
        Offset(
          (i * slotW) + (slotW - lblPainter.width) / 2,
          baseLineY + 6,
        ),
      );
    }
  }

  String _compactNum(double v, String sym) {
    final abs = v.abs();
    final sign = v < 0 ? '-' : '';
    if (abs >= 10000000) {
      return '$sign$sym${(abs / 10000000).toStringAsFixed(1)}Cr';
    } else if (abs >= 100000) {
      return '$sign$sym${(abs / 100000).toStringAsFixed(1)}L';
    } else if (abs >= 1000) {
      return '$sign$sym${(abs / 1000).toStringAsFixed(1)}K';
    }
    return '$sign$sym${abs.toStringAsFixed(0)}';
  }

  @override
  bool shouldRepaint(covariant _ProgressBarChartPainter oldDelegate) => true;
}

class _SizeShareDonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  final String centerLabel;
  final Color textColor;

  _SizeShareDonutPainter({
    required this.values,
    required this.colors,
    required this.centerLabel,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold(0.0, (a, b) => a + b);
    if (total <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);

    double startAngle = -math.pi / 2;
    for (int i = 0; i < values.length; i++) {
      final sweep = (values[i] / total) * 2 * math.pi;
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }

    final tp = TextPainter(
      text: TextSpan(
        text: centerLabel,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: radius * 1.4);
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _SizeShareDonutPainter oldDelegate) => true;
}
