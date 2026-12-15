import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'workout_screen.dart';
import 'settings_screen.dart';
import 'splash_screen.dart';
import 'login_screen.dart';
import 'api_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  // When the session can't be refreshed any more, send the user back to login.
  ApiService.onSessionExpired = () {
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  };
  runApp(const ForgeApp());
}

class ForgeApp extends StatelessWidget {
  const ForgeApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FORGE',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.black,
      ),
      builder: (context, child) {
        return Container(
          color: Colors.black,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: child!,
            ),
          ),
        );
      },
      home: const SplashScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({Key? key}) : super(key: key);

  @override
  MainScreenState createState() => MainScreenState();
}

class MainScreenState extends State<MainScreen> {
  int currentIndex = 0;
  // Tabs are built the first time they're opened, so app start only loads Home.
  final Set<int> _visited = {0};

  void changePage(int index) {
    setState(() {
      currentIndex = index;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: IndexedStack(
        index: currentIndex,
        children: [
          HomeScreen(currentIndex: currentIndex),
          _visited.contains(1) ? WorkoutScreen(currentIndex: currentIndex) : const SizedBox.shrink(),
          _visited.contains(2) ? SettingsScreen(currentIndex: currentIndex) : const SizedBox.shrink(),
        ],
      ),
    );
  }
}