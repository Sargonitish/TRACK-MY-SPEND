import 'package:flutter/services.dart';
import 'package:spendtrack/models/upi_qr_data.dart';

class UpiLauncherService {
  UpiLauncherService._();

  static const MethodChannel _channel = MethodChannel('com.spendtrack/upi');

  static Future<List<InstalledUpiApp>> getInstalledUpiApps() async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>(
        'getInstalledUpiApps',
      );
      if (raw == null) return <InstalledUpiApp>[];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(InstalledUpiApp.fromMap)
          .where((app) => app.packageName.isNotEmpty)
          .toList();
    } on MissingPluginException {
      return <InstalledUpiApp>[];
    } on PlatformException {
      return <InstalledUpiApp>[];
    }
  }

  static Future<bool> launchUpiIntent({
    required String uri,
    String? packageName,
  }) async {
    try {
      final launched = await _channel.invokeMethod<bool>(
        'launchUpiIntent',
        <String, Object?>{
          'uri': uri,
          'packageName': packageName,
        },
      );
      return launched ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> openUpiApp(String packageName) async {
    try {
      final launched = await _channel.invokeMethod<bool>(
        'openUpiApp',
        <String, Object?>{'packageName': packageName},
      );
      return launched ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
