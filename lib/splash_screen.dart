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
    // Show the logo for at least as long as before, while the server wakes up.
    final minDelay = Future.delayed(const Duration(seconds: 3));

    var slowShown = false;
    final wake = ApiService.wakeUp();
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted && !slowShown) {
        slowShown = true;
        setState(() => _status = 'Waking up the server…');
      }
    });
    final awake = await wake;
    slowShown = true;
    await minDelay;
    if (!mounted) return;

    if (!awake) {
      setState(() => _status = 'Server is taking long. Trying anyway…');
    }

    final isLoggedIn = await ApiService.isLoggedIn();
    if (!isLoggedIn) {
      _go(const LoginScreen());
      return;
    }

    final me = await ApiService.getMe();
    if (me['success'] != true) {
      if (me['expired'] == true) {
        await ApiService.logout();
      }
      _go(const LoginScreen());
      return;
    }

    final calibrated = await ApiService.isCalibrated();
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
