import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_theme.dart';

class PlantDetailScreen extends ConsumerStatefulWidget {
  final String plantName;

  const PlantDetailScreen({super.key, required this.plantName});

  @override
  ConsumerState<PlantDetailScreen> createState() => _PlantDetailScreenState();
}

class _PlantDetailScreenState extends ConsumerState<PlantDetailScreen> {
  final ImagePicker _picker = ImagePicker();
  Map<String, dynamic>? _plant;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadPlant();
  }

  Future<void> _loadPlant() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _plant = null;
        _isLoading = false;
      });
      return;
    }

    final decodedName = Uri.decodeComponent(widget.plantName);

    try {
      final response = await Supabase.instance.client
          .from('plants')
          .select(
              'id, name, species, health_status, last_watered, created_at, image_url')
          .eq('user_id', user.id)
          .eq('name', decodedName)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (!mounted) return;
      setState(() {
        _plant = response;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _plant = null;
        _isLoading = false;
      });
    }
  }

  Future<void> _markWatered() async {
    if (_plant == null || _isSaving) return;

    final plantId = _plant!['id'];
    if (plantId == null) return;

    setState(() => _isSaving = true);
    try {
      await Supabase.instance.client.from('plants').update({
        'last_watered': DateTime.now().toUtc().toIso8601String(),
        'health_status': 'Healthy',
      }).eq('id', plantId);

      await _loadPlant();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Plant watered and saved.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update watering: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _addOrEditPhoto() async {
    if (_plant == null || _isSaving) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Upload Photo'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    final image = await _picker.pickImage(source: source, imageQuality: 85);
    if (image == null) return;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    setState(() => _isSaving = true);
    try {
      final plantId = _plant!['id']?.toString();
      if (plantId == null) throw Exception('Missing plant id.');

      final bytes = await image.readAsBytes();
      final extension =
          image.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
      final path =
          '${user.id}/$plantId-${DateTime.now().millisecondsSinceEpoch}.$extension';

      await Supabase.instance.client.storage.from('plant_images').uploadBinary(
          path, bytes,
          fileOptions: const FileOptions(upsert: true));

      final publicUrl = Supabase.instance.client.storage
          .from('plant_images')
          .getPublicUrl(path);

      await Supabase.instance.client.from('plants').update({
        'image_url': publicUrl,
      }).eq('id', plantId);

      await _loadPlant();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update photo: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor =
        isDark ? const Color(0xFF021B12) : AppTheme.backgroundLight;
    final panelColor = isDark ? const Color(0xFF052718) : Colors.white;
    final sectionColor =
        isDark ? const Color(0xFF0D2D1D) : const Color(0xFFE8F2E7);
    final chipColor =
        isDark ? const Color(0xFF2A3230) : const Color(0xFFDCE7DC);
    final textPrimary = isDark ? Colors.white : const Color(0xFF102117);
    final textSecondary =
        isDark ? const Color(0xFFD3DDD6) : const Color(0xFF3D4D43);
    final iconBubble = isDark ? const Color(0xFF1A6B2F) : AppTheme.primaryGreen;

    final displayName = Uri.decodeComponent(widget.plantName);

    if (_isLoading) {
      return Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(title: Text(displayName)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_plant == null) {
      return Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(title: Text(displayName)),
        body: const Center(child: Text('Plant not found.')),
      );
    }

    final name = (_plant!['name'] ?? displayName).toString();
    final species = (_plant!['species'] ?? 'Plant species').toString();
    final health = (_plant!['health_status'] ?? 'Unknown').toString();
    final imageUrl = _plant!['image_url']?.toString();
    final createdAt = _toDateTime(_plant!['created_at']);
    final lastWatered = _toDateTime(_plant!['last_watered']);

    final nextWatering = lastWatered?.add(const Duration(days: 7));

    final timeline = <Map<String, dynamic>>[];
    if (lastWatered != null) {
      timeline.add({
        'title': 'Plant watered and soil moisture reset.',
        'date': _formatDate(lastWatered),
        'icon': Icons.water_drop,
        'sort': lastWatered,
      });
    }
    if (imageUrl != null && imageUrl.isNotEmpty) {
      timeline.add({
        'title': 'Growth photo is attached to this plant profile.',
        'date': createdAt != null ? _formatDate(createdAt) : 'Date unavailable',
        'icon': Icons.camera_alt,
        'sort': createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      });
    }
    if (createdAt != null) {
      timeline.add({
        'title': 'Plant added to your garden.',
        'date': _formatDate(createdAt),
        'icon': Icons.local_florist,
        'sort': createdAt,
      });
    }
    timeline.sort(
        (a, b) => (b['sort'] as DateTime).compareTo(a['sort'] as DateTime));

    final careGuide = [
      'Water: Every 7-10 days',
      'Fertilizer: General houseplant feed every 4 weeks',
      'Sunlight: 3-6 hours indirect light',
      'Temperature: 18C - 27C',
      'Humidity: 40% - 60%',
    ];

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(name),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 220,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFC9D4CA),
                borderRadius: BorderRadius.circular(28),
              ),
              clipBehavior: Clip.hardEdge,
              child: imageUrl != null && imageUrl.isNotEmpty
                  ? Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 52,
                          color: Color(0xFFF5F7F4),
                        ),
                      ),
                    )
                  : const Center(
                      child: Icon(
                        Icons.local_florist,
                        size: 52,
                        color: Color(0xFFF5F7F4),
                      ),
                    ),
            ),
            const SizedBox(height: 16),
            Text(
              species,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(color: textSecondary, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _buildInfoChip(
                  context,
                  Icons.water_drop_outlined,
                  'Last watered ${lastWatered != null ? _formatDate(lastWatered) : 'Unknown'}',
                  chipColor,
                  textPrimary,
                ),
                _buildInfoChip(
                  context,
                  Icons.alarm_on_outlined,
                  'Next ${nextWatering != null ? _formatDate(nextWatering) : 'Unknown'}',
                  chipColor,
                  textPrimary,
                ),
                _buildInfoChip(
                  context,
                  Icons.spa_outlined,
                  'Health: $health',
                  chipColor,
                  textPrimary,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: sectionColor,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Care Guide',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 14),
                  for (final line in careGuide)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        line,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _markWatered,
                    icon: const Icon(Icons.water_drop, size: 18),
                    label: const Text('Mark Watered'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.lightGreen,
                      foregroundColor: Colors.black87,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isSaving ? null : _addOrEditPhoto,
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: Text(imageUrl == null || imageUrl.isEmpty
                        ? 'Add Photo'
                        : 'Edit Photo'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      foregroundColor: AppTheme.lightGreen,
                      side: const BorderSide(color: AppTheme.lightGreen),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Care Timeline',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(color: textPrimary, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: panelColor,
                borderRadius: BorderRadius.circular(26),
              ),
              child: timeline.isEmpty
                  ? Text(
                      'No timeline events yet.',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(color: textSecondary),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: timeline.length,
                      itemBuilder: (context, index) {
                        final item = timeline[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: iconBubble,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(item['icon'] as IconData,
                                    color: const Color(0xFFD6F3DA), size: 24),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['title'] as String,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            color: textPrimary,
                                            fontWeight: FontWeight.w500,
                                            height: 1.3,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item['date'] as String,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            color: textSecondary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  DateTime? _toDateTime(dynamic value) {
    if (value == null) return null;
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    final day = date.day.toString().padLeft(2, '0');
    return '$day ${months[date.month - 1]} ${date.year}';
  }

  Widget _buildInfoChip(
    BuildContext context,
    IconData icon,
    String label,
    Color background,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: textColor),
          const SizedBox(width: 10),
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(color: textColor, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
