import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math';
import 'api_service.dart';
import 'main.dart';
import 'log_workout_screen.dart';
import 'ai_screen.dart';
import 'login_screen.dart';
import 'dart:typed_data';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';
import 'progress_screen.dart';
import 'coach_screen.dart';
import 'checkin_screen.dart';
import 'notifications_screen.dart';
import 'widgets/streak_calendar.dart';
import 'widgets/gemini_mark.dart';


class HomeScreen extends StatefulWidget {
  final int currentIndex;
  const HomeScreen({Key? key, required this.currentIndex}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Color bgColor = Color(0xFF000000);

  static const Color ivoryWhite = Color(0xFFFFFFFF);
  static const Color midGrey = Color(0xFFA0A0A0);
  static const Color cardColor = Color(0xFF111111);
  static const Color cardBorder = Color(0xFF222222);

  String aliasName = "";
  String? profileImageUrl;
  Uint8List? _imageBytes;
bool _isLoading = true;
  Map<String, dynamic>? _overview;
  Map<String, dynamic>? _checkin;
  int _unread = 0;

  final List<String> quotes = [
    "The iron never lies to you.",
    "Your only competition is who you were yesterday.",
    "Strong body, stronger mind.",
    "Excuses burn zero calories.",
    "Don't wish for it. Work for it.",
    "Train insane or remain the same.",
    "SORE TODAY, STRONG TOMORROW",
    "The pain you feel today is the strength you feel tomorrow.",
  ];

  late String currentQuote;

  @override
void initState() {
  super.initState();
  currentQuote = quotes[Random().nextInt(quotes.length)];
  _loadUser();
  _loadDashboard();
}

@override
void didUpdateWidget(covariant HomeScreen oldWidget) {
  super.didUpdateWidget(oldWidget);
  if (widget.currentIndex == 0 && oldWidget.currentIndex != 0) _loadDashboard();
}

void _loadUser() async {
  // Show the cached name instantly, then confirm with the server.
  final cached = await ApiService.cachedName();
  if (cached != null && cached.isNotEmpty && mounted) setState(() => aliasName = cached);
  final result = await ApiService.getMe();
  if (result['success'] && mounted) {
    setState(() {
      aliasName = result['data']['name'] ?? 'FORGE';
      _isLoading = false;
    });
  }
  _loadProfileImage();
}

Future<void> _loadDashboard() async {
  final results = await Future.wait([
    ApiService.getProgressOverview(),
    ApiService.getCheckinSummary(),
    ApiService.getNotifications(),
  ]);
  if (!mounted) return;
  setState(() {
    if (results[0]['success'] == true) _overview = Map<String, dynamic>.from(results[0]['data']);
    if (results[1]['success'] == true) _checkin = Map<String, dynamic>.from(results[1]['data']);
    if (results[2]['success'] == true) _unread = (results[2]['data']['unread'] ?? 0) as int;
  });
}

Future<void> _open(Widget page) async {
  await Navigator.push(context, Forge.route(page));
  _loadDashboard();
}

  Future<void> _loadProfileImage() async {
    final prefs = await SharedPreferences.getInstance();
    final imgString = prefs.getString('profile_image');
    if (imgString != null && imgString.isNotEmpty) {
      try {
        final bytes = base64Decode(imgString);
        setState(() => _imageBytes = bytes);
      } catch (_) {}
    }
  }

  void _openSettings() {
    final mainScreen = context.findAncestorStateOfType<MainScreenState>();
    mainScreen?.changePage(2);
  }

  Future<void> _confirmLogout() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF111111),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text('Forge Out?',
            style: GoogleFonts.bebasNeue(color: ivoryWhite, fontSize: 20)),
        content: Text('Do you want to forge out from the app?',
            style: GoogleFonts.dmSans(color: ivoryWhite, fontSize: 14)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel',
                style: GoogleFonts.bebasNeue(color: midGrey, fontSize: 14)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('OK',
                style: GoogleFonts.bebasNeue(color: ivoryWhite, fontSize: 14)),
          ),
        ],
      ),
    );

    if (result == true) {
      await ApiService.logout();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  String getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  String getInitials(String alias) {
    List<String> parts = alias.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return alias.substring(0, min(2, alias.length)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.home_rounded, color: ivoryWhite, size: 28),
                  const Spacer(),
                  _buildBell(),
                  const SizedBox(width: 14),
                  Column(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: const Color(0xFF222222),
                        backgroundImage: _imageBytes != null
                            ? MemoryImage(_imageBytes!) as ImageProvider
                            : (profileImageUrl != null ? NetworkImage(profileImageUrl!) : null),
                        child: _imageBytes == null && profileImageUrl == null
                            ? Text(
                                aliasName.isEmpty ? '' : getInitials(aliasName),
                                style: GoogleFonts.dmSans(
                                  color: ivoryWhite,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: () => _showProfileMenu(context),
                        child: Icon(Icons.more_horiz, color: midGrey, size: 20),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Body: the original home view fills the first screen exactly as before;
            // the new streak / calendar / weekly cards sit below it (scroll down).
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => RefreshIndicator(
                  color: Colors.black,
                  backgroundColor: ivoryWhite,
                  onRefresh: _loadDashboard,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      SizedBox(
                        height: constraints.maxHeight,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _chip(const GeminiMark(size: 17), 'Ask Gemini', () => _open(const AiScreen())),
                                const SizedBox(width: 10),
                                _chip(const Icon(Icons.forum_outlined, color: Color(0xFFFFFFFF), size: 16),
                                    'COACH', () => _open(const CoachScreen())),
                              ],
                            ),

                            // Greeting + Quote centered
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(getGreeting(),
                                      style: GoogleFonts.bebasNeue(color: midGrey, fontSize: 28, letterSpacing: 2)),
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 250),
                                    child: aliasName.isEmpty
                                        ? const Padding(
                                            padding: EdgeInsets.symmetric(vertical: 8),
                                            child: Skeleton(height: 40, width: 180))
                                        : Text(
                                            aliasName,
                                            key: ValueKey(aliasName),
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.bebasNeue(
                                                color: ivoryWhite, fontSize: 52, letterSpacing: 3, height: 0.9),
                                          ),
                                  ),
                                  const SizedBox(height: 24),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                    decoration: BoxDecoration(
                                      color: cardColor,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: cardBorder),
                                    ),
                                    child: Text(
                                      currentQuote.toUpperCase(),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.bebasNeue(
                                          color: ivoryWhite, fontSize: 16, letterSpacing: 2, height: 1.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Cards at bottom
                            _buildActionCard(
                              title: 'LOG WORKOUT',
                              subtitle: 'Record your session',
                              onTap: () => _open(const LogWorkoutScreen()),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),

                      // New: streak, calendar, weekly stats
                      if (_checkin != null && _checkin!['due'] == true) ...[
                        _checkinBanner(),
                        const SizedBox(height: 14),
                      ],
                      _overview == null
                          ? const _StreakSkeleton()
                          : StreakCalendarCard(
                              streak: Map<String, dynamic>.from(_overview!['streak']),
                              calendar: List<Map<String, dynamic>>.from(
                                  (_overview!['calendar'] as List).map((e) => Map<String, dynamic>.from(e))),
                            ),
                      const SizedBox(height: 14),
                      _overview == null
                          ? const Skeleton(height: 96, radius: 14)
                          : _weekCard(Map<String, dynamic>.from(_overview!['week'])),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom nav
            _buildBottomNav(),
          ],
        ),
      ),
    );
  }

  Widget _chip(Widget icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 6),
            Text(label,
                style: GoogleFonts.dmSans(
                    color: ivoryWhite,
                    fontSize: label == label.toUpperCase() ? 12 : 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: label == label.toUpperCase() ? 1.5 : 0.2)),
          ],
        ),
      ),
    );
  }

  Widget _buildBell() {
    return GestureDetector(
      onTap: () => _open(const NotificationsScreen()),
      child: SizedBox(
        width: 32,
        height: 32,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Center(child: Icon(Icons.notifications_none_rounded, color: Colors.white, size: 26)),
            if (_unread > 0)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(color: Forge.red, borderRadius: BorderRadius.circular(10)),
                  child: Text(_unread > 9 ? '9+' : '$_unread',
                      style: GoogleFonts.dmSans(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _checkinBanner() {
    return GestureDetector(
      onTap: () => _open(const CheckinScreen()),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ivoryWhite.withOpacity(0.6)),
        ),
        child: Row(
          children: [
            const Icon(Icons.monitor_weight_outlined, color: Colors.white, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('MONTHLY CHECK-IN', style: GoogleFonts.bebasNeue(color: ivoryWhite, fontSize: 20, letterSpacing: 2)),
                  Text('Log your weight to update your BMI trend',
                      style: GoogleFonts.dmSans(color: midGrey, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }

  Widget _weekCard(Map<String, dynamic> week) {
    final now = Map<String, dynamic>.from(week['this_week']);
    final last = Map<String, dynamic>.from(week['last_week']);
    Widget stat(String label, String value, num cur, num prev) {
      final up = cur > prev;
      final down = cur < prev;
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(value, style: GoogleFonts.bebasNeue(color: ivoryWhite, fontSize: 28, letterSpacing: 1)),
                if (up || down) ...[
                  const SizedBox(width: 4),
                  Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                      size: 14, color: up ? Forge.green : midGrey),
                ],
              ],
            ),
            Text(label, style: GoogleFonts.dmSans(color: midGrey, fontSize: 11)),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: () => _open(const ProgressScreen()),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('THIS WEEK', style: GoogleFonts.bebasNeue(color: midGrey, fontSize: 16, letterSpacing: 2)),
                const Spacer(),
                Text('PROGRESS', style: GoogleFonts.bebasNeue(color: ivoryWhite, fontSize: 16, letterSpacing: 2)),
                const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 20),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                stat('workouts', '${now['workouts']}', now['workouts'], last['workouts']),
                stat('sets', '${now['sets']}', now['sets'], last['sets']),
                stat('kg volume', fmtKg(now['volume_kg'] as num), now['volume_kg'], last['volume_kg']),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cardBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.bebasNeue(
                    color: ivoryWhite,
                    fontSize: 22,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: GoogleFonts.dmSans(
                    color: midGrey,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: ivoryWhite,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.add, color: Colors.black, size: 22),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 16),
    decoration: BoxDecoration(
      color: bgColor,
      border: Border(
        top: BorderSide(color: cardBorder, width: 0.5),
      ),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildNavItem(icon: Icons.home_rounded, index: 0),
        _buildNavItem(icon: Icons.fitness_center_rounded, index: 1),
        _buildNavItem(icon: Icons.settings_rounded, index: 2),
      ],
    ),
  );
}

Widget _buildNavItem({required IconData icon, required int index}) {
  final isActive = widget.currentIndex == index;
  return GestureDetector(
    onTap: () {
      if (index == 0) {
        _loadProfileImage();
      }
      final mainScreen = context.findAncestorStateOfType<MainScreenState>();
      mainScreen?.changePage(index);
    },
    child: Icon(
      icon,
      color: isActive ? ivoryWhite : midGrey,
      size: isActive ? 28 : 26,
    ),
  );
}

  void _showProfileMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111111),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildMenuOption(
              Icons.person_outline,
              'Edit Profile',
              () {
                Navigator.pop(context);
                _openSettings();
              },
            ),
            _buildMenuOption(
              Icons.notifications_none_rounded,
              'Notifications',
              () {
                Navigator.pop(context);
                _openSettings();
              },
            ),
            _buildMenuOption(
              Icons.logout_rounded,
              'Log Out',
              () {
                Navigator.pop(context);
                _confirmLogout();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuOption(
      IconData icon, String label, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: ivoryWhite, size: 22),
      title: Text(
        label,
        style: GoogleFonts.dmSans(color: ivoryWhite, fontSize: 15),
      ),
      onTap: onTap,
    );
  }
}

class _StreakSkeleton extends StatelessWidget {
  const _StreakSkeleton();
  @override
  Widget build(BuildContext context) => const Skeleton(height: 260, radius: 14);
}
