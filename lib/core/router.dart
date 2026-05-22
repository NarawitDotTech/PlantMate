import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Placeholder screens for router
import '../presentation/main_scaffold.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/garden/presentation/home_screen.dart';
import '../features/garden/presentation/my_garden_screen.dart';
import '../features/garden/presentation/plant_detail_screen.dart';
import '../features/plant_identification/presentation/scan_screen.dart';
import '../features/chatbot/presentation/chat_screen.dart';
import '../features/auth/presentation/profile_screen.dart';
import '../features/iot_dashboard/presentation/iot_dashboard_screen.dart';
import '../features/iot_dashboard/presentation/device_setup_screen.dart';

class AuthStateNotifier extends ChangeNotifier {
  AuthStateNotifier() {
    _checkSessionReady();
  }

  bool _isSessionReady = false;
  late final StreamSubscription<AuthState> _subscription;

  Future<void> _checkSessionReady() async {
    // Wait for initial auth state to be loaded
    await Future.delayed(const Duration(milliseconds: 500));
    _isSessionReady = true;
    notifyListeners();
    
    // Then listen for changes
    _subscription = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      notifyListeners();
    });
  }

  bool get isSessionReady => _isSessionReady;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final authNotifier = AuthStateNotifier();
  ref.onDispose(authNotifier.dispose);

  return GoRouter(
    initialLocation: '/login',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      // Wait for session to be restored from local storage
      if (!authNotifier.isSessionReady) {
        debugPrint('⏳ SESSION NOT READY YET - waiting...');
        return null; // Stay on current route
      }

      final currentSession = Supabase.instance.client.auth.currentSession;
      final isLoggedIn = currentSession != null;
      final isOnLogin = state.matchedLocation == '/login';
      
      debugPrint('🔐 ROUTER REDIRECT: isLoggedIn=$isLoggedIn, isOnLogin=$isOnLogin, session=${currentSession?.user.email ?? "none"}');

      if (!isLoggedIn && !isOnLogin) {
        debugPrint('❌ NOT LOGGED IN → Redirecting to /login');
        return '/login';
      }
      if (isLoggedIn && isOnLogin) {
        debugPrint('✅ LOGGED IN on /login → Redirecting to /home');
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/garden',
            builder: (context, state) => const MyGardenScreen(),
          ),
          GoRoute(
            path: '/scan',
            builder: (context, state) => const ScanScreen(),
          ),
          GoRoute(
            path: '/iot',
            builder: (context, state) => const IotDashboardScreen(),
            routes: [
              GoRoute(
                path: 'setup',
                builder: (context, state) => const DeviceSetupScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/chat',
        builder: (context, state) => const ChatScreen(),
      ),
      GoRoute(
        path: '/plant/:name',
        builder: (context, state) => PlantDetailScreen(plantName: state.pathParameters['name'] ?? 'Plant'),
      ),
    ],
  );
});
