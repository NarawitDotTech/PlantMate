import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/app_theme.dart';
import '../data/garden_plants_provider.dart';
import '../data/location_weather_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gardenPlantsAsync = ref.watch(gardenPlantsProvider);
    final weatherAsync = ref.watch(locationWeatherProvider);

    final plants = gardenPlantsAsync.value ?? const <Map<String, dynamic>>[];
    final plantCount = plants.length;
    final waterTodayCount = plants.where((plant) {
      final watered = plant['lastWateredAt'];
      if (watered is! DateTime) return false;
      final now = DateTime.now();
      return watered.year == now.year &&
          watered.month == now.month &&
          watered.day == now.day;
    }).length;
    final healthChecks = plants.where((plant) {
      final health = (plant['health'] ?? '').toString().toLowerCase();
      return health.isNotEmpty && health != 'unknown';
    }).length;

    final weatherText = weatherAsync.when(
      data: (weather) {
        if (weather == null) {
          return 'Location weather unavailable. Enable location to see local temperature and humidity.';
        }
        return 'Now ${weather.temperatureC.toStringAsFixed(1)}C, humidity ${weather.humidity}%. ${weather.advisory()}';
      },
      loading: () => 'Fetching local weather for today...',
      error: (_, __) =>
          'Could not load local weather. Check internet/location and try again.',
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plant mate'),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: () => context.push('/chat'),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back, Plant Parent',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Track growth, detect issues, and keep your garden thriving.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: isDark ? Colors.grey[300] : Colors.grey[700]),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      weatherText,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: isDark ? Colors.grey[400] : Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Grid Stats
            Row(
              children: [
                Expanded(
                    child: _buildStatCard(context, Icons.local_florist,
                        '$plantCount', 'Plants', isDark)),
                const SizedBox(width: 16),
                Expanded(
                    child: _buildStatCard(context, Icons.water_drop,
                        '$waterTodayCount', 'Water Today', isDark)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                    child: _buildStatCard(
                        context, Icons.bolt, '0 days', 'Streak', isDark)),
                const SizedBox(width: 16),
                Expanded(
                    child: _buildStatCard(context, Icons.health_and_safety,
                        '$healthChecks', 'Health Checks', isDark)),
              ],
            ),

            const SizedBox(height: 24),

            // Quick Actions
            Text(
              'Quick Actions',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                ElevatedButton.icon(
                  onPressed: () => context.go('/garden'),
                  icon: const Icon(Icons.local_florist, size: 18),
                  label: const Text('My Garden'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.lightGreen,
                    foregroundColor: Colors.black87,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => context.push('/chat'),
                  icon: const Icon(Icons.chat, size: 18),
                  label: const Text('Plant Doctor'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.lightGreen,
                    foregroundColor: Colors.black87,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/scan'),
                  icon: const Icon(Icons.healing, size: 18),
                  label: const Text('Health Check'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    foregroundColor: AppTheme.lightGreen,
                    side: const BorderSide(color: AppTheme.lightGreen),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, IconData icon, String value,
      String label, bool isDark) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon,
                color: isDark ? Colors.white : AppTheme.primaryGreen, size: 28),
            const SizedBox(height: 16),
            Text(value,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: isDark ? Colors.grey[400] : Colors.grey[600])),
          ],
        ),
      ),
    );
  }
}
