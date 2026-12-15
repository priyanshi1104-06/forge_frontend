import 'package:flutter/material.dart';
import 'api_service.dart';
import 'theme.dart';

/// In-app notification inbox. Opening it marks everything as read.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({Key? key}) : super(key: key);

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<dynamic>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await ApiService.getNotifications();
    if (!mounted) return;
    setState(() => _items = r['success'] == true ? List.from(r['data']['notifications']) : []);
    if (r['success'] != true) {
      Forge.snack(context, r['message'] ?? 'Could not load notifications');
    } else if ((r['data']['unread'] ?? 0) > 0) {
      ApiService.markNotificationsRead();
    }
  }

  IconData _icon(String? kind) {
    switch (kind) {
      case 'pr':
        return Icons.emoji_events_outlined;
      case 'streak':
        return Icons.local_fire_department_rounded;
      case 'checkin':
        return Icons.monitor_weight_outlined;
      case 'nudge':
        return Icons.fitness_center_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  String _ago(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${d.day}/${d.month}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Forge.bg,
      body: SafeArea(
        child: Column(
          children: [
            const ForgeTopBar(title: 'NOTIFICATIONS'),
            Expanded(
              child: RefreshIndicator(
                color: Forge.white,
                backgroundColor: Forge.card,
                onRefresh: _load,
                child: _list(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list() {
    if (_items == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: List.generate(
            4, (_) => const Padding(padding: EdgeInsets.only(bottom: 10), child: Skeleton(height: 68, radius: 14))),
      );
    }
    if (_items!.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          const Icon(Icons.notifications_none_rounded, color: Color(0xFF444444), size: 48),
          const SizedBox(height: 12),
          Text('ALL CAUGHT UP', textAlign: TextAlign.center, style: Forge.display(22, color: Forge.grey)),
          const SizedBox(height: 4),
          Text('New PRs, streak alerts and check-in reminders land here.',
              textAlign: TextAlign.center, style: Forge.body(13, color: const Color(0xFF666666))),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: _items!.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final n = _items![i];
        final unread = n['read'] != true;
        return ForgeCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_icon(n['kind']), color: unread ? Forge.flame : Forge.grey, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${n['title']}', style: Forge.body(14, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('${n['body']}', style: Forge.body(13, color: Forge.grey, height: 1.35)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(_ago(n['created_at']), style: Forge.body(11, color: const Color(0xFF666666))),
            ],
          ),
        );
      },
    );
  }
}
