import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

class WeatherSnapshot {
  final double temperatureC;
  final int humidity;

  const WeatherSnapshot({required this.temperatureC, required this.humidity});

  String advisory() {
    if (humidity >= 70) {
      return 'Humidity is high today. Consider reducing watering volume.';
    }
    if (humidity <= 35) {
      return 'Air is dry today. Monitor soil moisture closely.';
    }
    return 'Weather is moderate today. Keep your usual care routine.';
  }
}

final locationWeatherProvider = FutureProvider<WeatherSnapshot?>((ref) async {
  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) return null;

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }

  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    return null;
  }

  final position = await Geolocator.getCurrentPosition(
    desiredAccuracy: LocationAccuracy.low,
  );

  final dio = Dio();
  final response = await dio.get(
    'https://api.open-meteo.com/v1/forecast',
    queryParameters: {
      'latitude': position.latitude,
      'longitude': position.longitude,
      'current': 'temperature_2m,relative_humidity_2m',
      'timezone': 'auto',
      'forecast_days': 1,
    },
  );

  final current = response.data['current'] as Map<String, dynamic>?;
  if (current == null) return null;

  final temperature = (current['temperature_2m'] as num?)?.toDouble();
  final humidity = (current['relative_humidity_2m'] as num?)?.toInt();

  if (temperature == null || humidity == null) return null;
  return WeatherSnapshot(temperatureC: temperature, humidity: humidity);
});
