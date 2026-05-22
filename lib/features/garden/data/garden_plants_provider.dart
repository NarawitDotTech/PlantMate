import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final gardenPlantsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  if (user == null) return [];

  try {
    final rows = await client
        .from('plants')
        .select('name, species, health_status, last_watered')
        .eq('user_id', user.id)
        .order('created_at', ascending: false);

    return (rows as List).map((row) {
      final item = row as Map<String, dynamic>;
      final lastWateredRaw = item['last_watered'] as String?;
      final lastWateredAt = lastWateredRaw != null
          ? DateTime.tryParse(lastWateredRaw)?.toLocal()
          : null;

      return {
        'name': item['name'] ?? 'Unknown Plant',
        'species': item['species'] ?? 'Unknown species',
        'health': item['health_status'] ?? 'Unknown',
        'watered': _formatLastWatered(lastWateredAt),
        'lastWateredAt': lastWateredAt,
        'sunlight': 'Unknown',
        'soil': 'Unknown',
        'icon': _iconForSpecies(item['species'] as String?),
      };
    }).toList(growable: false);
  } catch (_) {
    // If backend is not set up yet, safely fallback to an empty garden.
    return [];
  }
});

String _formatLastWatered(DateTime? dateTime) {
  if (dateTime == null) {
    return 'Unknown';
  }

  final now = DateTime.now();
  final dateOnlyNow = DateTime(now.year, now.month, now.day);
  final dateOnlyWatered = DateTime(dateTime.year, dateTime.month, dateTime.day);
  final diffDays = dateOnlyNow.difference(dateOnlyWatered).inDays;

  if (diffDays <= 0) return 'Today';
  if (diffDays == 1) return '1 day ago';
  return '$diffDays days ago';
}

IconData _iconForSpecies(String? species) {
  final normalized = (species ?? '').toLowerCase();
  if (normalized.contains('aloe')) {
    return Icons.spa;
  }
  if (normalized.contains('monstera')) {
    return Icons.eco;
  }
  if (normalized.contains('ficus')) {
    return Icons.local_florist;
  }
  if (normalized.contains('snake') || normalized.contains('dracaena')) {
    return Icons.grass;
  }
  return Icons.local_florist;
}
