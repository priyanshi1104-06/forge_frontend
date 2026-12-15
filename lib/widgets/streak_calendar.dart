import 'package:flutter/material.dart';
import '../theme.dart';

/// Streak counter + this month's training calendar for the Home screen.
class StreakCalendarCard extends StatelessWidget {
  final Map<String, dynamic> streak;
  final List<Map<String, dynamic>> calendar;
  final DateTime? month;

  const StreakCalendarCard({Key? key, required this.streak, required this.calendar, this.month})
      : super(key: key);

  static const _months = [
    'JANUARY', 'FEBRUARY', 'MARCH', 'APRIL', 'MAY', 'JUNE',
    'JULY', 'AUGUST', 'SEPTEMBER', 'OCTOBER', 'NOVEMBER', 'DECEMBER'
  ];

  @override
  Widget build(BuildContext context) {
    final current = (streak['current'] ?? 0) as int;
    final best = (streak['best'] ?? 0) as int;
    final trainedToday = streak['trained_today'] == true;
    final atRisk = streak['at_risk'] == true;

    final now = DateTime.now();
    final shown = month ?? DateTime(now.year, now.month);
    final trained = <int>{};
    for (final d in calendar) {
      final parsed = DateTime.tryParse('${d['date']}');
      if (parsed != null && parsed.month == shown.month && parsed.year == shown.year && (d['workouts'] ?? 0) > 0) {
        trained.add(parsed.day);
      }
    }

    String status;
    Color statusColor;
    if (trainedToday) {
      status = 'Trained today. Streak safe.';
      statusColor = Forge.green;
    } else if (atRisk) {
      status = 'Train today to keep your streak!';
      statusColor = Forge.flame;
    } else {
      status = current == 0 ? 'Log a workout to start a streak.' : '';
      statusColor = Forge.grey;
    }

    return ForgeCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Icon(Icons.local_fire_department_rounded,
                  color: current > 0 ? Forge.flame : const Color(0xFF444444), size: 34),
              const SizedBox(width: 6),
              Text('$current', style: Forge.display(44, spacing: 1)),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('DAY STREAK', style: Forge.display(16, color: Forge.grey)),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('BEST $best', style: Forge.display(16, color: Forge.grey)),
              ),
            ],
          ),
          if (status.isNotEmpty) Text(status, style: Forge.body(13, color: statusColor)),
          const SizedBox(height: 16),
          Text('${_months[shown.month - 1]} ${shown.year}', style: Forge.display(16, color: Forge.grey)),
          const SizedBox(height: 8),
          _grid(shown, trained, now),
        ],
      ),
    );
  }

  Widget _grid(DateTime shown, Set<int> trained, DateTime now) {
    final daysInMonth = DateTime(shown.year, shown.month + 1, 0).day;
    final lead = DateTime(shown.year, shown.month, 1).weekday - 1; // Monday first
    final cells = <Widget>[
      for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
        Center(child: Text(d, style: Forge.body(11, color: const Color(0xFF666666), weight: FontWeight.w600))),
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
    ];
    for (var day = 1; day <= daysInMonth; day++) {
      final isToday = shown.year == now.year && shown.month == now.month && day == now.day;
      final done = trained.contains(day);
      cells.add(Center(
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: done ? Forge.white : Colors.transparent,
            shape: BoxShape.circle,
            border: isToday && !done ? Border.all(color: Forge.grey) : null,
          ),
          alignment: Alignment.center,
          child: Text('$day',
              style: Forge.body(12,
                  color: done ? Colors.black : (isToday ? Forge.white : const Color(0xFF777777)),
                  weight: done || isToday ? FontWeight.w700 : FontWeight.w400)),
        ),
      ));
    }
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4,
      childAspectRatio: 1.35,
      children: cells,
    );
  }
}
