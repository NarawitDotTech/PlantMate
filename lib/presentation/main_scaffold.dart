import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class MainScaffold extends StatelessWidget {
  final Widget child;

  const MainScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    final String location = GoRouterState.of(context).uri.toString();
    
    int currentIndex = 0;
    if (location.startsWith('/home')) currentIndex = 0;
    if (location.startsWith('/garden')) currentIndex = 1;
    if (location.startsWith('/scan')) currentIndex = 2;
    if (location.startsWith('/iot')) currentIndex = 3;
    if (location.startsWith('/profile')) currentIndex = 4;

    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      currentIndex: currentIndex,
      onTap: (index) {
        switch (index) {
          case 0:
            context.go('/home');
            break;
          case 1:
            context.go('/garden');
            break;
          case 2:
            context.go('/scan');
            break;
          case 3:
            context.go('/iot');
            break;
          case 4:
            context.go('/profile');
            break;
        }
      },
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined),
          activeIcon: Icon(Icons.home),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.local_florist_outlined),
          activeIcon: Icon(Icons.local_florist),
          label: 'My Garden',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.document_scanner_outlined),
          activeIcon: Icon(Icons.document_scanner),
          label: 'Scan',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.sensors_outlined),
          activeIcon: Icon(Icons.sensors),
          label: 'IoT',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          activeIcon: Icon(Icons.person),
          label: 'Profile',
        ),
      ],
    );
  }
}
