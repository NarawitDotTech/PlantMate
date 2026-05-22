import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_browser_client.dart';

MqttClient createMqttClient({
  required String brokerUrl,
  required String clientId,
  required int tcpPort,
  required int wsPort,
}) {
  final wsUrl = 'wss://$brokerUrl:$wsPort/mqtt';
  return MqttBrowserClient(wsUrl, clientId)
    ..port = wsPort
    ..keepAlivePeriod = 60
    ..connectTimeoutPeriod = 10000
    ..logging(on: false);
}
