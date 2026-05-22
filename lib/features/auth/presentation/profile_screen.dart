import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/app_theme.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          // User Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppTheme.primaryGreen.withOpacity(0.8),
                    child: const Icon(Icons.person, color: Colors.white),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Plant mate Gardener',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w500),
                      ),
                      Text(
                        'Care streak: 0 days',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: Colors.grey[400]),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Theme Settings Card
          Card(
            child: ListTile(
              leading: const Icon(Icons.brightness_auto_outlined),
              title: const Text('Theme'),
              subtitle: Text(
                isDark
                    ? 'Following system: Dark mode'
                    : 'Following system: Light mode',
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Actions Card
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: const Text('AI Plant Doctor'),
                  subtitle: const Text('Get answers for your plant concerns.'),
                  onTap: () => context.push('/chat'),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('About Plant mate'),
                  subtitle:
                      const Text('AI-powered assistant for modern plant care.'),
                  onTap: () {
                    showAboutDialog(
                      context: context,
                      applicationName: 'Plant mate',
                      applicationVersion: '1.0.0',
                      applicationIcon: const Icon(Icons.eco,
                          size: 40, color: AppTheme.primaryGreen),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.chat),
                  title: const Text('Open Chatbot'),
                  onTap: () => context.push('/chat'),
                ),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.redAccent),
                  title: const Text('Log Out'),
                  onTap: () async {
                    try {
                      await Supabase.instance.client.auth.signOut();
                    } catch (e) {
                      // Bypass error
                    } finally {
                      if (context.mounted) context.go('/login');
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
