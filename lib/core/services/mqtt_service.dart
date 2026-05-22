import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'mqtt_client_factory.dart';

class SensorData {
  final double soilMoisture;

  SensorData({required this.soilMoisture});

  factory SensorData.fromJson(Map<String, dynamic> json) {
    return SensorData(
      soilMoisture: (json['soil'] ?? 0.0).toDouble(),
    );
  }
}

// ── Paired device code persistence ───────────────────────────────────────────
const _kPairedCodeKey = 'paired_device_code';

final pairedDeviceCodeProvider =
    StateNotifierProvider<PairedDeviceCodeNotifier, String?>((ref) {
  return PairedDeviceCodeNotifier();
});

class PairedDeviceCodeNotifier extends StateNotifier<String?> {
  PairedDeviceCodeNotifier() : super(null) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString(_kPairedCodeKey);
  }

  Future<void> pair(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPairedCodeKey, code);
    state = code;
  }

  Future<void> unpair() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPairedCodeKey);
    state = null;
  }
}

// ── Sensor data stream (code-scoped) ─────────────────────────────────────────
final sensorDataProvider = StreamProvider.autoDispose<SensorData>((ref) {
  final code = ref.watch(pairedDeviceCodeProvider);
  if (code == null) return const Stream.empty();
  final service = ref.watch(mqttServiceProvider(code));
  return service.sensorStream;
});

final mqttServiceProvider =
    Provider.family.autoDispose<MqttService, String>((ref, code) {
  final service = MqttService(deviceCode: code);
  service.initialize();
  ref.onDispose(() => service.dispose());
  return service;
});

// ── MQTT Service ──────────────────────────────────────────────────────────────
class MqttService {
  final String deviceCode;
  MqttClient? _client;
  final _sensorController = StreamController<SensorData>.broadcast();

  MqttService({required this.deviceCode});

  Stream<SensorData> get sensorStream => _sensorController.stream;

  String get _topic => 'plantmate/sensors/$deviceCode';

  Future<void> initialize() async {
    print('[MQTT] initialize() called for code: $deviceCode');
    final brokerUrl = dotenv.env['MQTT_BROKER_URL'] ?? '';
    final tcpPort = int.tryParse(dotenv.env['MQTT_PORT'] ?? '8883') ?? 8883;
    final wsPort = 8884; // HiveMQ WebSocket TLS port for web/Chrome
    final username = dotenv.env['MQTT_USERNAME'] ?? '';
    final password = dotenv.env['MQTT_PASSWORD'] ?? '';
    final clientId = 'plantmate_${DateTime.now().millisecondsSinceEpoch}';

    print('[MQTT] broker=$brokerUrl port=$tcpPort user=$username');

    if (brokerUrl.isEmpty || username.isEmpty || password.isEmpty) {
      print('[MQTT] Missing credentials!');
      _sensorController.addError('Missing MQTT credentials in .env');
      return;
    }

    // Conditional factory: web → WebSocket client, native → TCP/TLS client
    _client = createMqttClient(
      brokerUrl: brokerUrl,
      clientId: clientId,
      tcpPort: tcpPort,
      wsPort: wsPort,
    );

    _client!.connectionMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .authenticateAs(username, password)
        .startClean();

    print('[MQTT] Attempting connect()...');
    try {
      await _client!.connect().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          _client?.disconnect();
          throw TimeoutException('Connection timed out after 15s');
        },
      );
    } on TimeoutException {
      print('[MQTT] Connection TIMED OUT');
      _sensorController.addError(
          'Connection timed out.\nMake sure your phone has internet and the MQTT broker is reachable.');
      return;
    } on SocketException catch (e) {
      print('[MQTT] SocketException: $e');
      _client?.disconnect();
      _sensorController.addError('Network error: $e');
      return;
    } catch (e) {
      print('[MQTT] connect error: $e');
      _client?.disconnect();
      _sensorController.addError('Could not connect to MQTT broker: $e');
      return;
    }

    print('[MQTT] connect() returned — state: ${_client!.connectionStatus?.state}');
    if (_client!.connectionStatus?.state == MqttConnectionState.connected) {
      print('[MQTT] connected — subscribing to $_topic');
      _client!.subscribe(_topic, MqttQos.atLeastOnce);
      _client!.updates?.listen((List<MqttReceivedMessage<MqttMessage>> msgs) {
        final payload = msgs[0].payload as MqttPublishMessage;
        final pt = MqttPublishPayload.bytesToStringAsString(
            payload.payload.message);
        try {
          _sensorController.add(SensorData.fromJson(jsonDecode(pt)));
        } catch (e) {
          print('MQTT JSON parse error: $e');
        }
      });
    } else {
      final state = _client!.connectionStatus?.state;
      _client?.disconnect();
      _sensorController.addError('MQTT connection failed (state: $state).\nCheck your HiveMQ username/password in .env');
    }
  }

  void publishCommand(String action) {
    if (_client?.connectionStatus?.state != MqttConnectionState.connected) return;
    final commandTopic = 'plantmate/commands/$deviceCode';
    final builder = MqttClientPayloadBuilder();
    builder.addString('{"action":"$action"}');
    _client!.publishMessage(commandTopic, MqttQos.atLeastOnce, builder.payload!);
    print('[MQTT] Published command: $action to $commandTopic');
  }

  void dispose() {
    _client?.disconnect();
    _sensorController.close();
  }
}
