import 'package:flutter/services.dart';

class CompassSensorService {
  static const _channel = MethodChannel('sajda/hardware');

  static Future<bool> hasCompassSensor() async {
    try {
      final available = await _channel.invokeMethod<bool>('hasCompassSensor');
      return available ?? true;
    } on PlatformException {
      return true;
    } on MissingPluginException {
      return true;
    }
  }
}
