import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'login_screen.dart';
import 'main.dart';
import 'api_service.dart';
import 'calibrate_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );
    _controller.forward();
    _start();
  }

  Future<void> _start() async {
    // Short logo moment; the work below runs in parallel with it.
    final minDelay = Future.delayed(const Duration(milliseconds: 1100));

    final isLoggedIn = await ApiService.isLoggedIn();
    if (!isLoggedIn) {
      ApiService.wakeUp(); // warm the server while the user types, don't wait for it
      await minDelay;
      _go(const LoginScreen());
      return;
    }

    // One call decides where to go: the profile (it also refreshes the session if needed).
    var showedWaking = false;
    final slow = Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted && !showedWaking) {
        showedWaking = true;
        setState(() => _status = 'Waking up the server…');
      }
    });
    var profile = await ApiService.getProfile();
    if (profile['success'] != true && profile['expired'] != true) {
      // Network hiccup or cold server: wait for it once, then retry.
      await ApiService.wakeUp();
      profile = await ApiService.getProfile();
    }
    showedWaking = true;
    slow.ignore();
    await minDelay;
    if (!mounted) return;

    if (profile['success'] != true) {
      if (profile['expired'] == true) await ApiService.logout();
      _go(const LoginScreen());
      return;
    }
    final calibrated = profile['data'] is Map && profile['data']['is_calibrated'] == true;
    if (calibrated) await ApiService.setCalibrated();
    _go(calibrated ? const MainScreen() : const CalibrateScreen());
  }

  void _go(Widget page) {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 800),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Image.asset(
                'assets/forge_logo.png',
                width: 300,
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 48,
            child: AnimatedOpacity(
              opacity: _status.isEmpty ? 0 : 1,
              duration: const Duration(milliseconds: 400),
              child: Text(
                _status,
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  color: const Color(0xFFA0A0A0),
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
