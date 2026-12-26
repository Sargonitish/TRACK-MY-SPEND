import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

@immutable
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.tagName,
    required this.version,
    required this.buildNumber,
    required this.releaseNotes,
    required this.apkDownloadUrl,
    required this.apkSizeBytes,
  });

  final String tagName;
  final String version;
  final int buildNumber;
  final String releaseNotes;
  final String apkDownloadUrl;
  final int apkSizeBytes;

  String get displayVersion =>
      buildNumber > 0 ? 'v$version ($buildNumber)' : 'v$version';
}

enum ApkInstallStatus { launched, needsPermission, fileMissing, error }

class UpdateService {
  UpdateService._();

  static const String kGithubOwner = 'Sargonitish';
  static const String kGithubRepo = 'TRACK-MY-SPEND';
  static const MethodChannel _channel = MethodChannel('com.spendtrack/updater');

  /// Parses tags like `v1.0.0+102`, `v1.2.3`, or `1.2.3+5`.
  static (String version, int buildNumber) parseReleaseTag(String tag) {
    final cleaned = tag.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final parts = cleaned.split('+');
    final version = parts[0].trim();
    final buildNumber =
        parts.length > 1 ? (int.tryParse(parts[1].trim()) ?? 0) : 0;
    return (version, buildNumber);
  }

  /// Returns true when the remote release is newer than the installed app.
  static bool isNewerRelease({
    required String currentVersion,
    required int currentBuildNumber,
    required String remoteVersion,
    required int remoteBuildNumber,
  }) {
    final semverCmp = _compareSemver(remoteVersion, currentVersion);
    if (semverCmp != 0) return semverCmp > 0;
    if (remoteBuildNumber > 0 && currentBuildNumber > 0) {
      return remoteBuildNumber > currentBuildNumber;
    }
    return false;
  }

  static int _compareSemver(String a, String b) {
    List<int> toParts(String s) => s
        .split('.')
        .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();

    final pa = toParts(a);
    final pb = toParts(b);
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  static Future<String> getInstalledVersionLabel() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return 'v${info.version} (${info.buildNumber})';
    } catch (_) {
      return 'v1.0.0';
    }
  }

  /// Checks GitHub Releases for a newer APK. Returns null if up-to-date,
  /// offline, or no APK asset is attached.
  static Future<AppUpdateInfo?> checkForUpdate({http.Client? client}) async {
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final info = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(info.buildNumber) ?? 0;

      final uri = Uri.parse(
        'https://api.github.com/repos/$kGithubOwner/$kGithubRepo/releases/latest',
      );
      final response = await httpClient.get(
        uri,
        headers: const <String, String>{
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'SpendTrack-Android',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;

      final tagName = (decoded['tag_name'] as String?) ?? '';
      if (tagName.isEmpty) return null;

      final assets = decoded['assets'];
      if (assets is! List) return null;

      Map<String, dynamic>? apkAsset;
      for (final item in assets) {
        if (item is Map<String, dynamic>) {
          final name = ((item['name'] as String?) ?? '').toLowerCase();
          if (name.endsWith('.apk')) {
            apkAsset = item;
            break;
          }
        }
      }
      if (apkAsset == null) return null;

      final downloadUrl = (apkAsset['browser_download_url'] as String?) ?? '';
      if (downloadUrl.isEmpty) return null;

      final (remoteVersion, remoteBuild) = parseReleaseTag(tagName);
      if (!isNewerRelease(
        currentVersion: info.version,
        currentBuildNumber: currentBuild,
        remoteVersion: remoteVersion,
        remoteBuildNumber: remoteBuild,
      )) {
        return null;
      }

      final notes = ((decoded['body'] as String?) ?? '').trim();
      final size = (apkAsset['size'] as num?)?.toInt() ?? 0;

      return AppUpdateInfo(
        tagName: tagName,
        version: remoteVersion,
        buildNumber: remoteBuild,
        releaseNotes:
            notes.isEmpty ? 'Bug fixes and improvements.' : notes,
        apkDownloadUrl: downloadUrl,
        apkSizeBytes: size,
      );
    } catch (_) {
      return null;
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  /// Downloads the release APK to the app cache directory with live progress.
  static Future<File> downloadApk(
    AppUpdateInfo update, {
    required void Function(double progress) onProgress,
  }) async {
    final client = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(update.apkDownloadUrl));
      request.headers['User-Agent'] = 'SpendTrack-Android';
      final response = await client.send(request);
      if (response.statusCode != 200) {
        throw Exception('Download failed (HTTP ${response.statusCode})');
      }

      final totalBytes = response.contentLength ?? update.apkSizeBytes;
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'spendtrack_update.apk'));
      if (await file.exists()) {
        await file.delete();
      }

      final sink = file.openWrite();
      var received = 0;
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (totalBytes > 0) {
          onProgress((received / totalBytes).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();
      onProgress(1.0);
      return file;
    } finally {
      client.close();
    }
  }

  /// Launches Android's native Package Installer for the downloaded APK.
  static Future<ApkInstallStatus> installApk(String filePath) async {
    try {
      final res = await _channel.invokeMethod<String>(
        'installApk',
        <String, Object?>{'filePath': filePath},
      );
      return switch (res) {
        'launched' => ApkInstallStatus.launched,
        'needs_permission' => ApkInstallStatus.needsPermission,
        'file_missing' => ApkInstallStatus.fileMissing,
        _ => ApkInstallStatus.error,
      };
    } on MissingPluginException {
      return ApkInstallStatus.error;
    } on PlatformException {
      return ApkInstallStatus.error;
    }
  }
}
