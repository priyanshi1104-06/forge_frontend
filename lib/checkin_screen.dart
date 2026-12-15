import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api_service.dart';
import 'theme.dart';

/// Monthly body check-in: weight (+ optional height), BMI and its trend.
class CheckinScreen extends StatefulWidget {
  const CheckinScreen({Key? key}) : super(key: key);

  @override
  State<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends State<CheckinScreen> {
  final _weight = TextEditingController();
  final _height = TextEditingController();
  Map<String, dynamic>? _summary;
  List<dynamic>? _history;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await Future.wait([ApiService.getCheckinSummary(), ApiService.getCheckins()]);
    if (!mounted) return;
    setState(() {
      _summary = r[0]['success'] == true ? Map<String, dynamic>.from(r[0]['data']) : {};
      _history = r[1]['success'] == true ? List.from(r[1]['data']) : [];
      final h = _summary?['height_cm'];
      if (h != null && _height.text.isEmpty) _height.text = _trim(h);
    });
  }

  String _trim(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  Future<void> _save() async {
    final w = double.tryParse(_weight.text.trim());
    final h = _height.text.trim().isEmpty ? null : double.tryParse(_height.text.trim());
    if (w == null || w < 20 || w > 400) {
      Forge.snack(context, 'Enter a weight between 20 and 400 kg');
      return;
    }
    if (h != null && (h < 100 || h > 250)) {
      Forge.snack(context, 'Height should be between 100 and 250 cm');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final r = await ApiService.createCheckin(weightKg: w, heightCm: h);
    if (!mounted) return;
    setState(() => _saving = false);
    if (r['success'] == true) {
      _weight.clear();
      Forge.snack(context, 'Check-in saved', error: false);
      _load();
    } else {
      Forge.snack(context, r['message'] ?? 'Could not save check-in');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Forge.bg,
      body: SafeArea(
        child: Column(
          children: [
            const ForgeTopBar(title: 'BODY CHECK-IN'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                children: [
                  const SectionLabel('NOW'),
                  _summary == null ? const Skeleton(height: 100, radius: 14) : _now(),
                  const SectionLabel('NEW CHECK-IN'),
                  _form(),
                  const SectionLabel('BMI TREND'),
                  _history == null ? const Skeleton(height: 200, radius: 14) : _trend(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _catColor(String? c) {
    switch (c) {
      case 'Normal':
        return Forge.green;
      case 'Underweight':
      case 'Overweight':
        return Forge.flame;
      case 'Obese':
        return Forge.red;
      default:
        return Forge.grey;
    }
  }

  Widget _now() {
    final s = _summary!;
    final bmi = s['bmi'];
    final last = DateTime.tryParse('${s['last_date']}');
    return ForgeCard(
      child: Row(
        children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['weight_kg'] == null ? '--' : '${_trim(s['weight_kg'])} KG', style: Forge.display(30, spacing: 1)),
              Text('WEIGHT', style: Forge.body(11, color: Forge.grey)),
            ]),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(bmi == null ? '--' : (bmi as num).toStringAsFixed(1), style: Forge.display(30, spacing: 1)),
              Text(s['category'] == null ? 'BMI' : 'BMI · ${s['category']}'.toUpperCase(),
                  style: Forge.body(11, color: _catColor(s['category']))),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(last == null ? 'NEVER' : '${last.day}/${last.month}', style: Forge.display(18, color: Forge.grey)),
            Text('LAST CHECK-IN', style: Forge.body(10, color: const Color(0xFF666666))),
          ]),
        ],
      ),
    );
  }

  InputDecoration _dec(String label, String suffix) => InputDecoration(
        labelText: label,
        suffixText: suffix,
        labelStyle: Forge.body(13, color: Forge.grey),
        suffixStyle: Forge.body(13, color: Forge.grey),
        filled: true,
        fillColor: Forge.field,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      );

  Widget _form() {
    final numeric = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    return ForgeCard(
      child: Column(
        children: [
          Row(children: [
            Expanded(
              child: TextField(
                controller: _weight,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: numeric,
                style: Forge.body(16),
                cursorColor: Forge.white,
                decoration: _dec('Weight', 'kg'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _height,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: numeric,
                style: Forge.body(16),
                cursorColor: Forge.white,
                decoration: _dec('Height (optional)', 'cm'),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          ForgeButton(label: 'SAVE CHECK-IN', loading: _saving, onTap: _save),
        ],
      ),
    );
  }

  Widget _trend() {
    final pts = _history!.where((c) => c['bmi'] != null).toList();
    if (pts.length < 2) {
      return ForgeCard(
        child: Text(
          pts.isEmpty
              ? 'Add your first check-in to start tracking BMI.'
              : 'Check in again next month to see your trend.',
          style: Forge.body(13, color: Forge.grey),
        ),
      );
    }
    final spots = [for (var i = 0; i < pts.length; i++) FlSpot(i.toDouble(), (pts[i]['bmi'] as num).toDouble())];
    final ys = spots.map((s) => s.y);
    final lo = ys.reduce((a, b) => a < b ? a : b);
    final hi = ys.reduce((a, b) => a > b ? a : b);
    final double minY = (lo < 18.5 ? lo : 18.5) - 1;
    final double maxY = (hi > 25 ? hi : 25.0) + 1;
    return ForgeCard(
      padding: const EdgeInsets.fromLTRB(8, 20, 16, 12),
      child: SizedBox(
        height: 190,
        child: LineChart(
          LineChartData(
            minY: minY,
            maxY: maxY,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            rangeAnnotations: RangeAnnotations(horizontalRangeAnnotations: [
              HorizontalRangeAnnotation(y1: 18.5, y2: 25, color: Forge.green.withValues(alpha: 0.08)),
            ]),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 32,
                  getTitlesWidget: (v, meta) => v == meta.max || v == meta.min
                      ? const SizedBox.shrink()
                      : Text(v.toStringAsFixed(0), style: Forge.body(10, color: const Color(0xFF777777))),
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => const Color(0xFF222222),
                getTooltipItems: (touched) => touched.map((t) {
                  final c = pts[t.x.toInt()];
                  final d = DateTime.tryParse('${c['date']}');
                  return LineTooltipItem(
                    'BMI ${(c['bmi'] as num).toStringAsFixed(1)} · ${_trim(c['weight_kg'])} kg\n${d == null ? '' : '${d.day}/${d.month}/${d.year}'}',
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
                dotData: const FlDotData(show: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
