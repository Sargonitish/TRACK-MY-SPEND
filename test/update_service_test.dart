import 'package:flutter_test/flutter_test.dart';
import 'package:spendtrack/services/update_service.dart';

void main() {
  group('UpdateService version comparison', () {
    test('parses GitHub release tags cleanly', () {
      expect(UpdateService.parseReleaseTag('v1.0.0+105'), ('1.0.0', 105));
      expect(UpdateService.parseReleaseTag('V1.2.3+12'), ('1.2.3', 12));
      expect(UpdateService.parseReleaseTag('v2.0.0'), ('2.0.0', 0));
    });

    test('detects newer build numbers and newer semver versions', () {
      expect(
        UpdateService.isNewerRelease(
          currentVersion: '1.0.0',
          currentBuildNumber: 1,
          remoteVersion: '1.0.0',
          remoteBuildNumber: 101,
        ),
        isTrue,
      );

      expect(
        UpdateService.isNewerRelease(
          currentVersion: '1.0.0',
          currentBuildNumber: 105,
          remoteVersion: '1.0.0',
          remoteBuildNumber: 105,
        ),
        isFalse,
      );

      expect(
        UpdateService.isNewerRelease(
          currentVersion: '1.0.0',
          currentBuildNumber: 105,
          remoteVersion: '1.1.0',
          remoteBuildNumber: 106,
        ),
        isTrue,
      );

      expect(
        UpdateService.isNewerRelease(
          currentVersion: '1.2.0',
          currentBuildNumber: 110,
          remoteVersion: '1.1.9',
          remoteBuildNumber: 200,
        ),
        isFalse,
      );
    });
  });
}
