import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/mqtt_service.dart';
import '../../../core/app_theme.dart';

enum _PlantState { dry, healthy, overwatered }

_PlantState _stateFromMoisture(double soil) {
  if (soil < 30) return _PlantState.dry;
  if (soil > 70) return _PlantState.overwatered;
  return _PlantState.healthy;
}

class _PlantConfig {
  final String emoji;
  final String label;
  final String description;
  final Color bgColor;
  final Color textColor;
  const _PlantConfig({
    required this.emoji,
    required this.label,
    required this.description,
    required this.bgColor,
    required this.textColor,
  });
}

class IotDashboardScreen extends ConsumerStatefulWidget {
  const IotDashboardScreen({super.key});

  @override
  ConsumerState<IotDashboardScreen> createState() => _IotDashboardScreenState();
}

class _IotDashboardScreenState extends ConsumerState<IotDashboardScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  bool _watering = false;
  late AnimationController _animController;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: -1, end: 1).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final code = ref.read(pairedDeviceCodeProvider);
      if (code != null) {
        ref.invalidate(mqttServiceProvider(code));
        ref.invalidate(sensorDataProvider);
      }
    }
  }

  Future<void> _onWater(String code) async {
    setState(() => _watering = true);
    final service = ref.read(mqttServiceProvider(code));
    service.publishCommand('water');
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _watering = false);
  }

  _PlantConfig _plantConfig(_PlantState state) {
    switch (state) {
      case _PlantState.dry:
        return _PlantConfig(
          emoji: '🥀',
          label: 'Needs Water',
          description: 'Soil is too dry.\nWater your plant now!',
          bgColor: Colors.orange[100]!,
          textColor: Colors.orange[800]!,
        );
      case _PlantState.healthy:
        return _PlantConfig(
          emoji: '🌿',
          label: 'Healthy',
          description: 'Your plant is happy!\nMoisture is just right.',
          bgColor: Colors.green[100]!,
          textColor: Colors.green[700]!,
        );
      case _PlantState.overwatered:
        return _PlantConfig(
          emoji: '💧',
          label: 'Overwatered',
          description: 'Too much water.\nLet the soil dry a bit.',
          bgColor: Colors.blue[100]!,
          textColor: Colors.blue[700]!,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pairedCode = ref.watch(pairedDeviceCodeProvider);

    if (pairedCode == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('IoT Dashboard')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.sensors_off_rounded, size: 72, color: Colors.grey[400]),
                const SizedBox(height: 20),
                const Text('No device connected',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Text(
                  'Pair your ESP32 to start\nreceiving live sensor data.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[600], height: 1.5),
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: () => context.push('/iot/setup'),
                  icon: const Icon(Icons.add_link_rounded),
                  label: const Text('Connect Device'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final sensorDataAsync = ref.watch(sensorDataProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Device #$pairedCode'),
        actions: [
          IconButton(
            icon: const Icon(Icons.link_off_rounded),
            tooltip: 'Disconnect device',
            onPressed: () async {
              await ref.read(pairedDeviceCodeProvider.notifier).unpair();
            },
          ),
        ],
      ),
      body: sensorDataAsync.when(
        data: (data) {
          final state = _stateFromMoisture(data.soilMoisture);
          final config = _plantConfig(state);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 16),
                // ── Animated plant ──────────────────────────────────────────
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 600),
                  child: AnimatedBuilder(
                    key: ValueKey(state),
                    animation: _anim,
                    builder: (context, child) {
                      Widget plantWidget;
                      switch (state) {
                        case _PlantState.dry:
                          plantWidget = Transform.rotate(
                            angle: _anim.value * 0.08,
                            child: child,
                          );
                        case _PlantState.healthy:
                          plantWidget = Transform.scale(
                            scale: 1.0 + _anim.value * 0.04,
                            child: child,
                          );
                        case _PlantState.overwatered:
                          plantWidget = Transform.translate(
                            offset: Offset(0, _anim.value * 5),
                            child: child,
                          );
                      }
                      return plantWidget;
                    },
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: config.bgColor,
                        boxShadow: [
                          BoxShadow(
                            color: config.bgColor.withOpacity(0.6),
                            blurRadius: 30,
                            spreadRadius: 8,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(config.emoji,
                            style: const TextStyle(fontSize: 80)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                // ── Status label ────────────────────────────────────────────
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: Text(
                    key: ValueKey(state),
                    config.label,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: config.textColor,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  config.description,
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 15, color: Colors.grey[600], height: 1.4),
                ),
                const SizedBox(height: 28),
                // ── Soil moisture bar ───────────────────────────────────────
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Soil Moisture',
                              style: TextStyle(
                                  color: Colors.grey[600], fontSize: 13)),
                          Text('${data.soilMoisture.toStringAsFixed(1)}%',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: config.textColor)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: data.soilMoisture / 100),
                          duration: const Duration(milliseconds: 800),
                          builder: (context, value, _) =>
                              LinearProgressIndicator(
                            value: value,
                            minHeight: 14,
                            backgroundColor: Colors.grey[300],
                            valueColor:
                                AlwaysStoppedAnimation(config.textColor),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('0%  Dry',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey[400])),
                          Text('30% ── 70%',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey[400])),
                          Text('Wet  100%',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey[400])),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                // ── Water button ────────────────────────────────────────────
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: _watering ? null : () => _onWater(pairedCode),
                    icon: _watering
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.water_rounded),
                    label: Text(_watering ? 'Watering...' : 'Water Plant'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[600],
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      textStyle: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppTheme.primaryGreen),
              const SizedBox(height: 20),
              const Text('Waiting for ESP32...',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Text('Make sure your ESP32 is powered on.',
                  style: TextStyle(color: Colors.grey[500], fontSize: 13)),
            ],
          ),
        ),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.wifi_off_rounded, size: 64, color: Colors.grey[400]),
                const SizedBox(height: 16),
                const Text('Could not connect',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Check your MQTT credentials in .env.',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: Colors.grey[500], fontSize: 13)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
