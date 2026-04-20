import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../../ai_assistant/screens/voice_assistant_screen.dart';
import '../../home/screens/home_screen.dart';
import '../../help_centers/screens/help_centers_screen.dart';
import '../../profile/screens/profile_screen.dart';
import '../../saved/screens/saved_schemes_screen.dart';
import '../../vault/screens/vault_screen.dart';

class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  static const Color _primaryColor = Color(0xFF156B3B);

  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeScreen(embeddedInDashboard: true),
    const SavedSchemesScreen(),
    const VaultScreen(),
    const HelpCentersScreen(),
    const ProfileScreen(),
  ];

  void _onTap(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageTransitionSwitcher(
        duration: const Duration(milliseconds: 300),
        reverse: false,
        transitionBuilder:
            (
              Widget child,
              Animation<double> primaryAnimation,
              Animation<double> secondaryAnimation,
            ) {
              return FadeThroughTransition(
                animation: primaryAnimation,
                secondaryAnimation: secondaryAnimation,
                child: child,
              );
            },
        child: SizedBox.expand(
          key: ValueKey<int>(_currentIndex),
          child: _screens[_currentIndex],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF0F9FF),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: _onTap,
            type: BottomNavigationBarType.fixed,
            selectedItemColor: _primaryColor,
            unselectedItemColor: Colors.blueGrey.shade400,
            backgroundColor: const Color(0xFFF0F9FF),
            elevation: 0,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.bookmark_rounded),
                label: 'Saved',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.folder_open_rounded),
                label: 'Vault',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.location_on_rounded),
                label: 'Help Centers',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF156B3B),
        foregroundColor: Colors.white,
        elevation: 8,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (context) => const VoiceAssistantScreen(),
            ),
          );
        },
        child: const Icon(Icons.auto_awesome_rounded),
      ),
    );
  }
}
