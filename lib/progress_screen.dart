import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'api_service.dart';
import 'checkin_screen.dart';
import 'theme.dart';

/// Progress: weekly stats, volume over time, PR history per lift and all PRs.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({Key? key}) : super(key: key);

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  Map<String, dynamic>? _week;
  List<dynamic>? _volume;
  List<String>? _lifts;
  List<dynamic>? _prs;
  String? _lift;
  List<dynamic>? _history;
  bool _historyLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      ApiService.getProgressOverview(),
      ApiService.getVolumeTrend(weeks: 12),
      ApiService.getLifts(),
      ApiService.getPRs(),
    ]);
    if (!mounted) return;
    final failed = results.firstWhere((r) => r['success'] != true, orElse: () => {});
    setState(() {
      if (failed.isNotEmpty) _error = failed['message']?.toString() ?? 'Could not load progress';
      if (results[0]['success'] == true) _week = Map<String, dynamic>.from(results[0]['data']['week']);
      if (results[1]['success'] == true) _volume = List.from(results[1]['data']);
      if (results[2]['success'] == true) _lifts = List<String>.from(results[2]['data']);
      if (results[3]['success'] == true) {
        _prs = List.from(results[3]['data'])
          ..sort((a, b) => (b['max_weight_kg'] as num).compareTo(a['max_weight_kg'] as num));
      }
    });
    if (_lifts != null && _lifts!.isNotEmpty) {
      final top = _prs != null && _prs!.isNotEmpty ? _prs!.first['exercise_name'] as String : _lifts!.first;
      _pickLift(_lifts!.contains(top) ? top : _lifts!.first);
    }
  }

  Future<void> _pickLift(String name) async {
    setState(() {
      _lift = name;
      _historyLoading = true;
    });
    final r = await ApiService.getLiftHistory(name);
    if (!mounted || _lift != name) return;
    setState(() {
      _history = r['success'] == true ? List.from(r['data']) : [];
      _historyLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Forge.bg,
      body: SafeArea(
        child: Column(
          children: [
            const ForgeTopBar(title: 'PROGRESS'),
            Expanded(
              child: RefreshIndicator(
                color: Forge.white,
                backgroundColor: Forge.card,
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(_error!, style: Forge.body(13, color: Forge.red)),
                      ),
                    const SectionLabel('THIS WEEK'),
                    _week == null ? const Skeleton(height: 110, radius: 14) : _weekGrid(),
                    const SectionLabel('WEEKLY VOLUME (KG)'),
                    _volume == null ? const Skeleton(height: 200, radius: 14) : _volumeChart(),
                    const SizedBox(height: 14),
                    ForgeCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      onTap: () => Navigator.push(context, Forge.route(const CheckinScreen())),
                      child: Row(children: [
                        const Icon(Icons.monitor_weight_outlined, color: Forge.grey, size: 22),
                        const SizedBox(width: 12),
                        Expanded(child: Text('BODY CHECK-IN & BMI', style: Forge.display(18, spacing: 1))),
                        const Icon(Icons.chevron_right, color: Forge.grey),
                      ]),
                    ),
                    const SectionLabel('LIFT HISTORY'),
                    _liftSection(),
                    const SectionLabel('PERSONAL RECORDS'),
                    _prList(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weekGrid() {
    final t = Map<String, dynamic>.from(_week!['this_week']);
    final l = Map<String, dynamic>.from(_week!['last_week']);
    Widget stat(String label, num now, num before, String Function(num) fmt) {
      final diff = now - before;
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(fmt(now), style: Forge.display(28, spacing: 1)),
            Text(label, style: Forge.body(11, color: Forge.grey)),
            const SizedBox(height: 2),
            Text(
              diff == 0 ? '= last wk' : '${diff > 0 ? '▲' : '▼'} ${fmt(diff.abs())} vs last wk',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Forge.body(10, color: diff > 0 ? Forge.green : (diff < 0 ? Forge.grey : const Color(0xFF666666))),
            ),
          ],
        ),
      );
    }

    String n(num v) => v.toInt().toString();
    return ForgeCard(
      child: Row(children: [
        stat('WORKOUTS', t['workouts'], l['workouts'], n),
        stat('MINUTES', t['minutes'], l['minutes'], n),
        stat('SETS', t['sets'], l['sets'], n),
        stat('VOLUME', t['volume_kg'], l['volume_kg'], (v) => v < 1000 ? '${fmtKg(v)} kg' : fmtKg(v)),
      ]),
    );
  }

  Widget _volumeChart() {
    final points = _volume!;
    final values = points.map((p) => (p['volume_kg'] as num).toDouble()).toList();
    final maxY = values.fold<double>(0, (a, b) => b > a ? b : a);
    if (maxY == 0) {
      return ForgeCard(
        child: Text('Log workouts with weights to see your volume trend.', style: Forge.body(13, color: Forge.grey)),
      );
    }
    return ForgeCard(
      padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
      child: SizedBox(
        height: 190,
        child: BarChart(
          BarChartData(
            maxY: maxY * 1.15,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxY / 3,
              getDrawingHorizontalLine: (_) => const FlLine(color: Forge.border, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => const Color(0xFF222222),
                getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                  '${fmtKg(rod.toY)} kg\n${_shortDate(points[group.x]['week_start'])}',
                  Forge.body(12),
                ),
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  interval: maxY / 3,
                  getTitlesWidget: (v, meta) => v == meta.max
                      ? const SizedBox.shrink()
                      : Text(fmtKg(v), style: Forge.body(10, color: const Color(0xFF777777))),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    if (i % 3 != 0 && i != points.length - 1) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_shortDate(points[i]['week_start']),
                          style: Forge.body(10, color: const Color(0xFF777777))),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < values.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: values[i],
                    width: 12,
                    color: i == values.length - 1 ? Forge.white : const Color(0xFF666666),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _liftSection() {
    if (_lifts == null) return const Skeleton(height: 240, radius: 14);
    if (_lifts!.isEmpty) {
      return ForgeCard(child: Text('No lifts logged yet.', style: Forge.body(13, color: Forge.grey)));
    }
    return ForgeCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _lifts!.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final name = _lifts![i];
                final selected = name == _lift;
                return GestureDetector(
                  onTap: () => _pickLift(name),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? Forge.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: selected ? Forge.white : Forge.border),
                    ),
                    child: Text(name.toUpperCase(),
                        style: Forge.display(14, color: selected ? Colors.black : Forge.grey, spacing: 1)),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(height: 180, child: _historyChart()),
        ],
      ),
    );
  }

  Widget _historyChart() {
    if (_historyLoading || _history == null) return const Skeleton(height: 180, radius: 10);
    final h = _history!;
    if (h.isEmpty) return Center(child: Text('No data for this lift.', style: Forge.body(13, color: Forge.grey)));
    final spots = [
      for (var i = 0; i < h.length; i++) FlSpot(i.toDouble(), (h[i]['weight_kg'] as num).toDouble()),
    ];
    final ys = spots.map((s) => s.y);
    final minY = ys.reduce((a, b) => a < b ? a : b);
    final maxY = ys.reduce((a, b) => a > b ? a : b);
    final pad = maxY == minY ? (maxY == 0 ? 5 : maxY * 0.1) : (maxY - minY) * 0.2;
    return LineChart(
      LineChartData(
        minY: (minY - pad).clamp(0, double.infinity).toDouble(),
        maxY: maxY + pad,
        minX: 0,
        maxX: h.length == 1 ? 1 : (h.length - 1).toDouble(),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => const FlLine(color: Forge.border, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (v, meta) => v == meta.max || v == meta.min
                  ? const SizedBox.shrink()
                  : Text(fmtKg(v), style: Forge.body(10, color: const Color(0xFF777777))),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => const Color(0xFF222222),
            getTooltipItems: (touched) => touched.map((t) {
              final p = h[t.x.toInt()];
              return LineTooltipItem(
                '${fmtKg(p['weight_kg'])} kg × ${p['reps']}\n${_shortDate(p['date'])}${p['is_pr'] == true ? '  PR' : ''}',
                Forge.body(12),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            preventCurveOverShooting: true,
            color: Forge.white,
            barWidth: 2.5,
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Forge.white.withValues(alpha: 0.18), Forge.white.withValues(alpha: 0)],
              ),
            ),
            dotData: FlDotData(
              getDotPainter: (spot, _, __, i) => FlDotCirclePainter(
                radius: h[i]['is_pr'] == true ? 4.5 : 2.5,
                color: h[i]['is_pr'] == true ? Forge.flame : Forge.white,
                strokeWidth: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _prList() {
    if (_prs == null) {
      return Column(children: List.generate(3, (_) => const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Skeleton(height: 54, radius: 12),
          )));
    }
    if (_prs!.isEmpty) {
      return ForgeCard(child: Text('Your PRs will show up here.', style: Forge.body(13, color: Forge.grey)));
    }
    return Column(
      children: [
        for (final pr in _prs!)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ForgeCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              onTap: () => _pickLift(pr['exercise_name']),
              child: Row(
                children: [
                  const Icon(Icons.emoji_events_outlined, color: Forge.flame, size: 20),
                  const SizedBox(width: 12),
                  Expanded(child: Text('${pr['exercise_name']}'.toUpperCase(), style: Forge.display(18, spacing: 1))),
                  Text('${fmtKg(pr['max_weight_kg'])} KG', style: Forge.display(18, spacing: 1)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _shortDate(dynamic iso) {
  final d = DateTime.tryParse('$iso');
  return d == null ? '' : '${d.day} ${_mon[d.month - 1]}';
}
