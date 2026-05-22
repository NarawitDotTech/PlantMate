 import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/app_theme.dart';
import '../../../data/datasources/plantnet_remote_datasource.dart';
import '../../garden/data/garden_plants_provider.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  CameraController? _cameraController;
  final ImagePicker _picker = ImagePicker();
  final PlantNetRemoteDataSource _plantNet = PlantNetRemoteDataSource();
  XFile? _selectedImage;
  bool _isAnalyzing = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isNotEmpty) {
        _cameraController = CameraController(
          cameras.first,
          ResolutionPreset.medium,
        );
        await _cameraController!.initialize();
        if (mounted) {
          setState(() {});
        }
      }
    } catch (e) {
      debugPrint('Error initializing camera: $e');
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Camera not available or permission denied.')));
      return;
    }
    try {
      final file = await _cameraController!.takePicture();
      setState(() => _selectedImage = file);
    } catch (e) {
      debugPrint('Error taking picture: $e');
    }
  }

  Future<void> _uploadPhoto() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() => _selectedImage = image);
    }
  }

  Future<void> _analyzePlant(bool isDisease) async {
    if (_selectedImage == null) return;

    setState(() => _isAnalyzing = true);

    try {
      final imageBytes = await _selectedImage!.readAsBytes();
      final response = await _plantNet.identifyPlant(
        imageBytes,
        fileName: _selectedImage!.name,
      );
      final results = (response['results'] as List?) ?? const [];

      if (results.isEmpty) {
        throw Exception(
            'No plant match found. Try a clearer leaf or flower photo.');
      }

      final parsed = results.take(5).map((item) {
        final row = item as Map<String, dynamic>;
        final species = row['species'] as Map<String, dynamic>?;
        final confidence = ((row['score'] as num?) ?? 0).toDouble();
        final commonNames = ((species?['commonNames'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(growable: false);

        return {
          'scientific': species?['scientificNameWithoutAuthor'] ??
              species?['scientificName'] ??
              'Unknown species',
          'common': commonNames.isNotEmpty ? commonNames.first : null,
          'confidence': confidence,
        };
      }).toList(growable: false);

      final best = parsed.first;
      if (!mounted) return;

      await showModalBottomSheet(
        context: context,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isDisease ? Icons.medical_services : Icons.psychology,
                      color: AppTheme.primaryGreen,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      isDisease ? 'Health Analysis' : 'Identification Result',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const Divider(height: 32),
                Text(
                  'Top match: ${best['scientific']}',
                  style: const TextStyle(
                    color: AppTheme.primaryGreen,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Confidence: ${((best['confidence'] as double) * 100).toStringAsFixed(1)}%',
                ),
                if (best['common'] != null) ...[
                  const SizedBox(height: 4),
                  Text('Common name: ${best['common']}'),
                ],
                if (isDisease) ...[
                  const SizedBox(height: 12),
                  Text(
                    (best['confidence'] as double) < 0.5
                        ? 'Low confidence result. Retake close-up leaf photos in good lighting.'
                        : 'Leaf appears recognizable. For disease confirmation, compare with multiple photos.',
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Top matches',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...parsed.map(
                  (match) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '- ${match['scientific']} (${((match['confidence'] as double) * 100).toStringAsFixed(1)}%)',
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          await _addToGarden(
                            name: (best['common'] as String?) ??
                                (best['scientific'] as String),
                            species: best['scientific'] as String,
                          );
                          if (context.mounted) Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryGreen,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Add To Garden'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Plant analysis failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }
  }

  Future<void> _addToGarden(
      {required String name, required String species}) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in first.')),
      );
      return;
    }

    try {
      String? imageUrl;
      if (_selectedImage != null) {
        final bytes = await _selectedImage!.readAsBytes();
        final extension =
            _selectedImage!.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
        final path =
            '${user.id}/${DateTime.now().millisecondsSinceEpoch}.$extension';

        await Supabase.instance.client.storage
            .from('plant_images')
            .uploadBinary(path, bytes,
                fileOptions: const FileOptions(upsert: true));

        imageUrl = Supabase.instance.client.storage
            .from('plant_images')
            .getPublicUrl(path);
      }

      await Supabase.instance.client.from('plants').insert({
        'user_id': user.id,
        'name': name,
        'species': species,
        'health_status': 'Healthy',
        'last_watered': DateTime.now().toUtc().toIso8601String(),
        'image_url': imageUrl,
      });

      ref.invalidate(gardenPlantsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added to garden.')),
      );
    } catch (e) {
      final errorText = e.toString();
      final friendlyMessage = errorText.contains('PGRST205')
          ? 'Supabase table plants is missing. Run the SQL setup in supabase_setup_instructions.md, then try again.'
          : 'Failed to add to garden: $e';
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Plant Scanner'),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Camera Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    // Camera Box
                    Container(
                      height: 300,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF2C2C2C)
                            : Colors.grey[300],
                        borderRadius: BorderRadius.circular(24),
                      ),
                      clipBehavior: Clip.hardEdge,
                      child: _selectedImage != null
                          ? FutureBuilder<Uint8List>(
                              future: _selectedImage!.readAsBytes(),
                              builder: (context, snapshot) {
                                if (snapshot.hasData) {
                                  return Image.memory(snapshot.data!,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: double.infinity);
                                }
                                return const Center(
                                    child: CircularProgressIndicator(
                                        color: AppTheme.primaryGreen));
                              },
                            )
                          : Center(
                              child: Icon(Icons.camera_alt,
                                  size: 80,
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.white70
                                      : Colors.black54),
                            ),
                    ),
                    const SizedBox(height: 16),

                    // Buttons Row
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _takePhoto,
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: const Text('Take Photo'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: BorderSide(color: Colors.grey.shade600),
                              foregroundColor:
                                  Theme.of(context).textTheme.bodyLarge?.color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _uploadPhoto,
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Upload Photo'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: BorderSide(color: Colors.grey.shade600),
                              foregroundColor:
                                  Theme.of(context).textTheme.bodyLarge?.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Bottom Actions
            ElevatedButton.icon(
              onPressed: _selectedImage == null || _isAnalyzing
                  ? null
                  : () => _analyzePlant(false),
              icon: _isAnalyzing ? const SizedBox() : const Icon(Icons.eco),
              label: _isAnalyzing
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Text('Identify Plant',
                      style: TextStyle(fontSize: 16)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30)),
              ),
            ),

            const SizedBox(height: 12),

            OutlinedButton.icon(
              onPressed: _selectedImage == null || _isAnalyzing
                  ? null
                  : () => _analyzePlant(true),
              icon: const Icon(Icons.shield_outlined),
              label: const Text('Leaf Health Analyzer',
                  style: TextStyle(fontSize: 16)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                side: BorderSide(color: Colors.grey.shade600),
                foregroundColor: Theme.of(context).textTheme.bodyLarge?.color,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
