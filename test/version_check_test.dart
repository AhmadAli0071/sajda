import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sajda_dataplus/models/update_policy.dart';
import 'package:sajda_dataplus/screens/update_gate_screen.dart';
import 'package:sajda_dataplus/services/version_check_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _storeUrl =
    'https://play.google.com/store/apps/details?id=com.sajda.dataplus';

Map<String, dynamic> _policyData({
  String minimum = '0.0.0',
  String latest = '',
  bool force = false,
  String message = '',
  String storeUrl = _storeUrl,
}) {
  return {
    'minimum_supported_version': minimum,
    'latest_version': latest,
    'store_url': storeUrl,
    'force_update': force,
    'update_message': message,
    'policy_version': 'test-1',
  };
}

VersionCheckService _service({
  required Future<Map<String, dynamic>> Function() fetchConfig,
  required Future<String> Function() installedVersion,
  Future<bool> Function(Uri uri)? launchStore,
  DateTime Function()? clock,
}) {
  return VersionCheckService.forTesting(
    fetchConfig: fetchConfig,
    loadInstalledVersion: installedVersion,
    loadPreferences: SharedPreferences.getInstance,
    launchStore: launchStore,
    clock: clock,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('VersionCheckService.compareVersions', () {
    test('older major version compares less', () {
      expect(
        VersionCheckService.compareVersions('1.0.3', '2.1.0'),
        lessThan(0),
      );
    });

    test('numeric segments compare numerically, not lexically', () {
      expect(
        VersionCheckService.compareVersions('1.2.9', '1.2.10'),
        lessThan(0),
      );
      expect(
        VersionCheckService.compareVersions('1.2.10', '1.2.9'),
        greaterThan(0),
      );
    });

    test('equal versions compare to zero', () {
      expect(VersionCheckService.compareVersions('2.1.0', '2.1.0'), 0);
    });

    test('build metadata (+N) is ignored', () {
      expect(VersionCheckService.compareVersions('1.0.3+4', '1.0.3'), 0);
      expect(
        VersionCheckService.compareVersions('1.0.3+4', '1.0.4'),
        lessThan(0),
      );
    });

    test('missing segments count as zero', () {
      expect(VersionCheckService.compareVersions('2', '2.0.0'), 0);
      expect(VersionCheckService.compareVersions('2', '2.0.1'), lessThan(0));
    });

    test('garbage inputs never throw and default to 0', () {
      expect(VersionCheckService.compareVersions('abc', '0.0.0'), 0);
      expect(VersionCheckService.compareVersions('', '1.0.0'), lessThan(0));
    });

    test('force gate triggers exactly when installed < required', () {
      expect(VersionCheckService.compareVersions('1.0.3', '2.1.0') < 0, isTrue);
      expect(
        VersionCheckService.compareVersions('2.1.0', '2.1.0') < 0,
        isFalse,
      );
      expect(
        VersionCheckService.compareVersions('3.0.0', '2.1.0') < 0,
        isFalse,
      );
    });
  });

  group('UpdatePolicy', () {
    test('minimum blocks below, but not at or above the minimum', () {
      final policy = UpdatePolicy.tryParse(
        _policyData(minimum: '1.0.6', latest: '1.1.0'),
      )!;

      expect(policy.requiresUpdate('1.0.5'), isTrue);
      expect(policy.requiresUpdate('1.0.6'), isFalse);
      expect(policy.requiresUpdate('1.0.7'), isFalse);
      expect(policy.offersOptionalUpdate('1.0.6'), isTrue);
      expect(policy.offersOptionalUpdate('1.1.0'), isFalse);
    });

    test('latest alone is optional, never mandatory', () {
      final policy = UpdatePolicy.tryParse(_policyData(latest: '1.1.0'))!;

      expect(policy.requiresUpdate('1.0.5'), isFalse);
      expect(policy.offersOptionalUpdate('1.0.5'), isTrue);
      expect(policy.offersOptionalUpdate('1.1.0'), isFalse);
    });

    test('force_update elevates latest but cannot weaken minimum', () {
      final forced = UpdatePolicy.tryParse(
        _policyData(minimum: '1.0.4', latest: '1.0.6', force: true),
      )!;
      final forcedBelowMinimum = UpdatePolicy.tryParse(
        _policyData(minimum: '1.0.8', latest: '1.0.6', force: true),
      )!;

      expect(forced.effectiveMinimumVersion, '1.0.6');
      expect(forced.requiresUpdate('1.0.5'), isTrue);
      expect(forced.requiresUpdate('1.0.6'), isFalse);
      expect(forcedBelowMinimum.effectiveMinimumVersion, '1.0.8');
      expect(forcedBelowMinimum.requiresUpdate('1.0.7'), isTrue);
    });

    test('legacy fields remain accepted', () {
      final policy = UpdatePolicy.tryParse({
        'min_required_version': '1.0.6',
        'latest_version': '1.1.0',
        'play_store_url': _storeUrl,
        'release_notes': 'Legacy note',
      })!;

      expect(policy.minimumSupportedVersion, '1.0.6');
      expect(policy.storeUrl, _storeUrl);
      expect(policy.message, 'Legacy note');
    });

    test('malformed versions reject the policy', () {
      expect(UpdatePolicy.tryParse(_policyData(minimum: '1.0.x')), isNull);
      expect(
        UpdatePolicy.tryParse(_policyData(latest: 'not-a-version')),
        isNull,
      );
    });

    test('untrusted store URL falls back to the official listing', () {
      final policy = UpdatePolicy.tryParse(
        _policyData(storeUrl: 'https://evil.example/update'),
      )!;

      expect(policy.storeUrl, UpdatePolicy.fallbackStoreUrl);
      expect(UpdatePolicy.isTrustedStoreUrl(policy.storeUrl), isTrue);
    });
  });

  group('VersionCheckService policy flow', () {
    test(
      'does not fetch more than once when initialize is called twice',
      () async {
        var fetchCount = 0;
        final service = _service(
          fetchConfig: () async {
            fetchCount++;
            return _policyData();
          },
          installedVersion: () async => '1.0.5',
        );

        await service.initialize();
        await service.initialize();

        expect(fetchCount, 1);
        expect(service.canEnterApp, isTrue);
      },
    );

    test('blocks below the minimum and exposes the required version', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minimum: '2.0.0'),
        installedVersion: () async => '1.0.5',
      );

      await service.initialize();

      expect(service.isGateRequired, isTrue);
      expect(service.canEnterApp, isFalse);
      expect(service.requiredVersion, '2.0.0');
    });

    test(
      'malformed remote response falls back to retry, not a false gate',
      () async {
        final service = _service(
          fetchConfig: () async => _policyData(minimum: 'broken'),
          installedVersion: () async => '1.0.5',
        );

        await service.initialize();

        expect(service.isGateRequired, isFalse);
        expect(service.needsRetry, isTrue);
        expect(service.canEnterApp, isFalse);
      },
    );

    test('offline first launch with no cache requires retry', () async {
      final service = _service(
        fetchConfig: () async => throw Exception('offline'),
        installedVersion: () async => '1.0.5',
      );

      await service.initialize();

      expect(service.needsRetry, isTrue);
      expect(service.canEnterApp, isFalse);
    });

    test('cached mandatory policy still blocks during an outage', () async {
      final first = _service(
        fetchConfig: () async => _policyData(minimum: '2.0.0'),
        installedVersion: () async => '1.0.5',
      );
      await first.initialize();
      expect(first.isGateRequired, isTrue);

      final offline = _service(
        fetchConfig: () async => throw Exception('offline'),
        installedVersion: () async => '1.0.5',
      );
      await offline.initialize();
      await pumpEventQueue();

      expect(offline.policy, isNotNull);
      expect(offline.isGateRequired, isTrue);
      expect(offline.needsRetry, isFalse);
      expect(offline.canEnterApp, isFalse);
    });

    test(
      'stale non-mandatory cache is not accepted after failed refresh',
      () async {
        final first = _service(
          fetchConfig: () async => _policyData(latest: '1.1.0'),
          installedVersion: () async => '1.1.0',
          clock: () => DateTime.utc(2026, 10, 1),
        );
        await first.initialize();
        expect(first.canEnterApp, isTrue);

        final offline = _service(
          fetchConfig: () async => throw Exception('offline'),
          installedVersion: () async => '1.1.0',
          clock: () => DateTime.utc(2026, 10, 28),
        );
        await offline.initialize();
        await pumpEventQueue();

        expect(offline.needsRetry, isTrue);
        expect(offline.canEnterApp, isFalse);
      },
    );

    test(
      're-checks the installed version and removes the gate after update',
      () async {
        var installed = '1.0.5';
        final service = _service(
          fetchConfig: () async => _policyData(minimum: '2.0.0'),
          installedVersion: () async => installed,
        );

        await service.initialize();
        expect(service.canEnterApp, isFalse);

        installed = '2.0.0';
        await service.refreshOnResume();

        expect(service.isGateRequired, isFalse);
        expect(service.canEnterApp, isTrue);
      },
    );

    test('returning from the store without updating keeps the gate', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minimum: '2.0.0'),
        installedVersion: () async => '1.0.5',
        launchStore: (_) async => true,
      );

      await service.initialize();
      expect(await service.openStore(), isTrue);
      await service.refreshOnResume();

      expect(service.isGateRequired, isTrue);
      expect(service.storeReturnUnresolved, isTrue);
      expect(service.canEnterApp, isFalse);
    });
  });

  group('UpdateGateScreen', () {
    testWidgets('blocks Android back navigation and has no dismiss action', (
      tester,
    ) async {
      final service = _service(
        fetchConfig: () async => _policyData(minimum: '2.0.0'),
        installedVersion: () async => '1.0.5',
      );
      await service.initialize();

      await tester.pumpWidget(
        MaterialApp(home: UpdateGateScreen(service: service)),
      );
      expect(find.text('Update Required'), findsOneWidget);
      expect(find.text('Later'), findsNothing);
      expect(find.text('Skip'), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(find.text('Update Required'), findsOneWidget);
      expect(service.canEnterApp, isFalse);
    });

    testWidgets('shows a clear error when the store cannot be opened', (
      tester,
    ) async {
      final service = _service(
        fetchConfig: () async => _policyData(minimum: '2.0.0'),
        installedVersion: () async => '1.0.5',
        launchStore: (_) async => false,
      );
      await service.initialize();

      await tester.pumpWidget(
        MaterialApp(home: UpdateGateScreen(service: service)),
      );
      await tester.tap(find.text('Update Now'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(find.textContaining('Could not open Google Play'), findsOneWidget);
      expect(service.canEnterApp, isFalse);
    });

    testWidgets('fits a small screen with scaled text without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _service(
        fetchConfig: () async => _policyData(minimum: '2.0.0'),
        installedVersion: () async => '1.0.5',
      );
      await service.initialize();

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.25)),
            child: child!,
          ),
          home: UpdateGateScreen(service: service),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Update Required'), findsOneWidget);
    });
  });
}
