import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/app_theme.dart';
import '../data/garden_plants_provider.dart';

class MyGardenScreen extends ConsumerWidget {
  const MyGardenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myPlantsAsync = ref.watch(gardenPlantsProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Garden'),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddPlantDialog(context, ref),
          )
        ],
      ),
      body: myPlantsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Unable to load your garden right now.'),
          ),
        ),
        data: (myPlants) {
          if (myPlants.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Your garden is empty. Add your first plant to get started.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: myPlants.length,
            itemBuilder: (context, index) {
              final plant = myPlants[index];
              final needsWater = plant['health'] == 'Needs Water';
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    final plantName =
                        Uri.encodeComponent(plant['name'] as String);
                    context.push('/plant/$plantName');
                  },
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.lightGreen.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(plant['icon'], color: AppTheme.primaryGreen),
                    ),
                    title: Text(plant['name'],
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        Text('Status: ${plant['health']}',
                            style: TextStyle(
                                color: needsWater
                                    ? Colors.red
                                    : (isDark
                                        ? Colors.green[300]
                                        : Colors.green[700]),
                                fontWeight: FontWeight.w500)),
                        const SizedBox(height: 4),
                        Text('Last Watered: ${plant['watered']}',
                            style: TextStyle(
                                color: isDark
                                    ? Colors.grey[400]
                                    : Colors.grey[600])),
                      ],
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: Icon(Icons.water_drop,
                              color: needsWater
                                  ? Colors.blue
                                  : Colors.blue.withValues(alpha: 0.3)),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text('Watered ${plant['name']}!')));
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showAddPlantDialog(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController();
    final speciesController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var healthStatus = 'Healthy';
    var isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add Plant'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      decoration:
                          const InputDecoration(labelText: 'Plant name'),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Plant name is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: speciesController,
                      decoration: const InputDecoration(
                          labelText: 'Species (optional)'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: healthStatus,
                      decoration:
                          const InputDecoration(labelText: 'Health status'),
                      items: const [
                        DropdownMenuItem(
                            value: 'Healthy', child: Text('Healthy')),
                        DropdownMenuItem(
                            value: 'Needs Water', child: Text('Needs Water')),
                        DropdownMenuItem(
                            value: 'Excellent', child: Text('Excellent')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            healthStatus = value;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSaving ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          final user =
                              Supabase.instance.client.auth.currentUser;
                          if (user == null) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Please log in first.')),
                              );
                            }
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                          });

                          try {
                            await Supabase.instance.client
                                .from('plants')
                                .insert({
                              'user_id': user.id,
                              'name': nameController.text.trim(),
                              'species': speciesController.text.trim().isEmpty
                                  ? null
                                  : speciesController.text.trim(),
                              'health_status': healthStatus,
                              'last_watered':
                                  DateTime.now().toUtc().toIso8601String(),
                            });

                            ref.invalidate(gardenPlantsProvider);
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Plant added successfully.')),
                              );
                            }
                          } catch (e) {
                            final errorText = e.toString();
                            final friendlyMessage = errorText.contains('PGRST205')
                                ? 'Supabase table plants is missing. Run the SQL setup in supabase_setup_instructions.md, then try again.'
                                : 'Failed to add plant: $e';
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(friendlyMessage)),
                              );
                            }
                            setDialogState(() {
                              isSaving = false;
                            });
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    speciesController.dispose();
  }
}
