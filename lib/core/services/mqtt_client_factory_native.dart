import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

MqttClient createMqttClient({
  required String brokerUrl,
  required String clientId,
  required int tcpPort,
  required int wsPort,
}) {
  // Raw MQTT over TLS (port 8883) — correct for MqttServerClient
  // Port 8884 is WebSocket-only; raw TLS must use 8883
  final client = MqttServerClient(brokerUrl, clientId)
    ..port = tcpPort
    ..secure = true
    ..keepAlivePeriod = 60
    ..connectTimeoutPeriod = 10000
    ..logging(on: false);
  client.setProtocolV311(); // HiveMQ Cloud requires MQTT 3.1.1, not 3.1
  client.onBadCertificate = (dynamic cert) => true;
  return client;
}
