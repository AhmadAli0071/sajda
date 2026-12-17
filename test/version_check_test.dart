import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sajda_dataplus/models/update_policy.dart';
import 'package:sajda_dataplus/screens/update_gate_screen.dart';
import 'package:sajda_dataplus/services/play_update_adapter.dart';
import 'package:sajda_dataplus/services/version_check_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _storeUrl =
    'https://play.google.com/store/apps/details?id=com.sajda.dataplus';

InstalledVersion _installed(String name, {int? code}) =>
    InstalledVersion(versionName: name, versionCode: code);

Map<String, dynamic> _policyData({
  String minimum = '0.0.0',
  String latest = '',
  bool force = false,
  String message = '',
  String storeUrl = _storeUrl,
  int? minCode,
  int? latestCode,
  String? latestName,
}) {
  return {
    'minimumSupportedVersionCode': minCode,
    'latestVersionCode': latestCode,
    'latestVersionName': latestName,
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
  required Future<InstalledVersion> Function() installedVersion,
  Future<bool> Function(Uri uri)? launchStore,
  PlayUpdateChecker? playCheck,
  PlayImmediateStarter? playStart,
  DateTime Function()? clock,
}) {
  return VersionCheckService.forTesting(
    fetchConfig: fetchConfig,
    loadInstalledVersion: installedVersion,
    loadPreferences: SharedPreferences.getInstance,
    launchStore: launchStore,
    playCheck: playCheck,
    playStart: playStart,
    clock: clock,
  );
}

const _playEligible = PlayUpdateStatus.ok(
  updateAvailable: true,
  updateInProgress: false,
  immediateAllowed: true,
  availableVersionCode: 10,
);

const _playInProgress = PlayUpdateStatus.ok(
  updateAvailable: false,
  updateInProgress: true,
  immediateAllowed: true,
  availableVersionCode: 10,
);

const _playNotAvailable = PlayUpdateStatus.ok(
  updateAvailable: false,
  updateInProgress: false,
  immediateAllowed: false,
  availableVersionCode: null,
);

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

  group('UpdatePolicy versionCode authority', () {
    test('parses integer versionCode fields from the payload', () {
      final policy = UpdatePolicy.tryParse(
        _policyData(minCode: 10, latestCode: 11, latestName: '1.0.9'),
      )!;

      expect(policy.minimumSupportedVersionCode, 10);
      expect(policy.latestVersionCode, 11);
      expect(policy.latestVersion, '1.0.9');
      expect(policy.effectiveMinimumVersionCode, 10);
    });

    test('numeric strings parse; malformed codes reject the policy', () {
      final fromString = UpdatePolicy.tryParse({
        'minimumSupportedVersionCode': '10',
        'latestVersionCode': '11',
      })!;
      expect(fromString.minimumSupportedVersionCode, 10);
      expect(fromString.latestVersionCode, 11);

      expect(
        UpdatePolicy.tryParse({'minimumSupportedVersionCode': 'abc'}),
        isNull,
      );
      expect(
        UpdatePolicy.tryParse({'minimumSupportedVersionCode': 10.5}),
        isNull,
      );
      expect(
        UpdatePolicy.tryParse({'latestVersionCode': -1}),
        isNull,
      );
      expect(
        UpdatePolicy.tryParse({'minimumSupportedVersionCode': 2100000001}),
        isNull,
      );
    });

    test('versionCode comparisons are integer, never string-based', () {
      final policy = UpdatePolicy.tryParse(_policyData(minCode: 10))!;

      // String comparison would wrongly treat "9" > "10".
      expect(policy.requiresUpdate('1.0.9', installedVersionCode: 9), isTrue);
      expect(policy.requiresUpdate('1.0.9', installedVersionCode: 10), isFalse);
      expect(policy.requiresUpdate('2.0.0', installedVersionCode: 11), isFalse);
    });

    test('same installed and minimum code requires no update', () {
      final policy = UpdatePolicy.tryParse(_policyData(minCode: 10))!;
      expect(policy.requiresUpdate('1.0.9', installedVersionCode: 10), isFalse);
    });

    test('force_update elevates the latest code to the floor', () {
      final policy = UpdatePolicy.tryParse(
        _policyData(minCode: 9, latestCode: 12, force: true),
      )!;
      expect(policy.effectiveMinimumVersionCode, 12);
      expect(policy.requiresUpdate('1.0.9', installedVersionCode: 11), isTrue);
      expect(policy.requiresUpdate('1.0.9', installedVersionCode: 12), isFalse);

      // Never weakens a higher configured minimum.
      final stronger = UpdatePolicy.tryParse(
        _policyData(minCode: 15, latestCode: 12, force: true),
      )!;
      expect(stronger.effectiveMinimumVersionCode, 15);
    });

    test('optional update uses the latest code when present', () {
      final policy = UpdatePolicy.tryParse(
        _policyData(minCode: 9, latestCode: 12),
      )!;

      expect(policy.requiresUpdate('1.0.9', installedVersionCode: 9), isFalse);
      expect(
        policy.offersOptionalUpdate('1.0.9', installedVersionCode: 9),
        isTrue,
      );
      expect(
        policy.offersOptionalUpdate('1.0.9', installedVersionCode: 12),
        isFalse,
      );
      // Never offers an optional update while mandatory is pending.
      expect(
        policy.offersOptionalUpdate('1.0.8', installedVersionCode: 8),
        isFalse,
      );
    });

    test('versionCode floor wins over a stale name floor', () {
      final policy = UpdatePolicy.tryParse(
        _policyData(minimum: '0.0.0', minCode: 10),
      )!;

      // Name says 0.0.0 (no floor) but the code floor is authoritative.
      expect(policy.requiresUpdate('1.0.9', installedVersionCode: 9), isTrue);
      expect(policy.requiresUpdate('1.0.9', installedVersionCode: 10), isFalse);
    });

    test('policy without code floor still uses name comparison', () {
      final policy = UpdatePolicy.tryParse(_policyData(minimum: '2.0.0'))!;
      expect(policy.minimumSupportedVersionCode, isNull);
      expect(policy.requiresUpdate('1.0.5', installedVersionCode: 9), isTrue);
      expect(policy.requiresUpdate('2.0.0', installedVersionCode: 9), isFalse);
    });
  });

  group('VersionCheckService versionCode gate', () {
    test('installed code equal to minimum allows entry', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 10),
      );

      await service.initialize();
      await pumpEventQueue();

      expect(service.isGateRequired, isFalse);
      expect(service.canEnterApp, isTrue);
    });

    test('installed code below minimum forces the gate', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
      );

      await service.initialize();
      await pumpEventQueue();

      expect(service.isGateRequired, isTrue);
      expect(service.canEnterApp, isFalse);
      expect(service.requiredVersionCode, 10);
      expect(service.installedVersionCode, 9);
    });

    test('installed code above minimum allows normal access', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.10', code: 11),
      );

      await service.initialize();
      await pumpEventQueue();

      expect(service.isGateRequired, isFalse);
      expect(service.canEnterApp, isTrue);
    });

    test('latest above installed with minimum met is an optional update', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 9, latestCode: 10),
        installedVersion: () async => _installed('1.0.8', code: 9),
      );

      await service.initialize();
      await pumpEventQueue();

      expect(service.isGateRequired, isFalse);
      expect(service.canEnterApp, isTrue);
      expect(service.offersOptionalUpdate, isTrue);
      expect(service.latestVersionCode, 10);
    });

    test('malformed versionCode payload becomes retry, never a false gate', () async {
      final service = _service(
        fetchConfig: () async => {
          'minimumSupportedVersionCode': 'not-a-code',
          'force_update': true,
        },
        installedVersion: () async => _installed('1.0.9', code: 9),
      );

      await service.initialize();
      await pumpEventQueue();

      expect(service.isGateRequired, isFalse);
      expect(service.needsRetry, isTrue);
      expect(service.canEnterApp, isFalse);
    });

    test('code policy with unreadable installed code blocks as unverifiable', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9'), // no code
      );

      await service.initialize();
      await pumpEventQueue();

      expect(service.isGateRequired, isFalse);
      expect(service.needsRetry, isTrue);
      expect(service.canEnterApp, isFalse);
    });

    test('cached mandatory versionCode policy survives an outage (app restart)', () async {
      final first = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
      );
      await first.initialize();
      await pumpEventQueue();
      expect(first.isGateRequired, isTrue);

      // Fresh service = app restart; backend now unreachable.
      final offline = _service(
        fetchConfig: () async => throw Exception('offline'),
        installedVersion: () async => _installed('1.0.9', code: 9),
      );
      await offline.initialize();
      await pumpEventQueue();

      expect(offline.policy, isNotNull);
      expect(offline.policy!.minimumSupportedVersionCode, 10);
      expect(offline.isGateRequired, isTrue);
      expect(offline.canEnterApp, isFalse);
    });
  });

  group('VersionCheckService Google Play flow', () {
    test('eligible Play update starts the IMMEDIATE flow', () async {
      var startCalls = 0;
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
        playCheck: () async => _playEligible,
        playStart: () async {
          startCalls++;
          return PlayStartOutcome.started;
        },
      );

      await service.initialize();
      await pumpEventQueue();

      expect(startCalls, 1);
      expect(service.isGateRequired, isTrue); // gate stays until verified
      expect(service.canEnterApp, isFalse);
    });

    test('Play unavailable (sideload) falls back to the store listing', () async {
      var storeOpens = 0;
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
        launchStore: (_) async {
          storeOpens++;
          return true;
        },
        playCheck: () async => const PlayUpdateStatus.unsupported('sideload'),
        playStart: () async => PlayStartOutcome.unsupported,
      );

      await service.initialize();
      await pumpEventQueue();

      expect(service.playPhase, PlayGatePhase.unavailable);
      expect(service.isGateRequired, isTrue);
      expect(service.canEnterApp, isFalse);

      final started = await service.startUpdateFromGate();
      expect(started, isTrue);
      expect(storeOpens, 1); // native unavailable → official listing
    });

    test('user cancelling the immediate update keeps the gate, no bypass', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
        playCheck: () async => _playEligible,
        playStart: () async => PlayStartOutcome.denied,
      );

      await service.initialize();
      await pumpEventQueue();

      expect(service.playPhase, PlayGatePhase.failed);
      expect(service.playDetail, 'cancelled');
      expect(service.isGateRequired, isTrue);
      expect(service.canEnterApp, isFalse);
    });

    test('an interrupted immediate update is resumed', () async {
      var startCalls = 0;
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
        playCheck: () async => _playInProgress,
        playStart: () async {
          startCalls++;
          return PlayStartOutcome.started;
        },
      );

      await service.initialize();
      await pumpEventQueue();

      expect(startCalls, 1);
      expect(service.isGateRequired, isTrue);
    });

    test('app resume during an update rechecks and re-attempts the flow', () async {
      var startCalls = 0;
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
        playCheck: () async => _playInProgress,
        playStart: () async {
          startCalls++;
          return PlayStartOutcome.started;
        },
      );

      await service.initialize();
      await pumpEventQueue();
      expect(startCalls, 1);

      await service.refreshOnResume();
      await pumpEventQueue();
      expect(startCalls, greaterThanOrEqualTo(2));
      expect(service.canEnterApp, isFalse); // still not updated
    });

    test('successful installation is verified before unlocking', () async {
      var code = 9;
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: code),
        playCheck: () async => _playEligible,
        playStart: () async => PlayStartOutcome.started,
      );

      await service.initialize();
      await pumpEventQueue();
      expect(service.canEnterApp, isFalse);

      // Play reports the install finished; the package now has code 10.
      code = 10;
      await service.refreshOnResume();
      await pumpEventQueue();

      expect(service.isGateRequired, isFalse);
      expect(service.canEnterApp, isTrue);
    });

    test('Play has no update yet: gate stays and no install is claimed', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
        playCheck: () async => _playNotAvailable,
        playStart: () async => PlayStartOutcome.failed,
      );

      await service.initialize();
      await pumpEventQueue();

      expect(service.playPhase, PlayGatePhase.notYetAvailable);
      expect(service.isGateRequired, isTrue);
      expect(service.canEnterApp, isFalse);
    });

    test('Play offering an update below the policy floor is not accepted', () async {
      var startCalls = 0;
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 12),
        installedVersion: () async => _installed('1.0.9', code: 9),
        playCheck: () async => const PlayUpdateStatus.ok(
          updateAvailable: true,
          updateInProgress: false,
          immediateAllowed: true,
          availableVersionCode: 10, // < floor 12
        ),
        playStart: () async {
          startCalls++;
          return PlayStartOutcome.started;
        },
      );

      await service.initialize();
      await pumpEventQueue();

      expect(startCalls, 0);
      expect(service.playPhase, PlayGatePhase.notYetAvailable);
      expect(service.canEnterApp, isFalse);
    });

    test('Update Now falls back to the store when Play refuses', () async {
      var storeOpens = 0;
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
        launchStore: (_) async {
          storeOpens++;
          return true;
        },
        playCheck: () async => _playEligible,
        playStart: () async => PlayStartOutcome.failed,
      );

      await service.initialize();
      await pumpEventQueue();

      final started = await service.startUpdateFromGate();
      expect(started, isTrue);
      expect(storeOpens, 1);
      expect(service.isGateRequired, isTrue);
    });

    test('a cancelled session does not re-prompt automatically on resume', () async {
      var startCalls = 0;
      var denied = false;
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
        playCheck: () async => _playEligible,
        playStart: () async {
          startCalls++;
          if (!denied) {
            denied = true;
            return PlayStartOutcome.denied;
          }
          return PlayStartOutcome.started;
        },
      );

      await service.initialize();
      await pumpEventQueue();
      expect(startCalls, 1);

      await service.refreshOnResume();
      await pumpEventQueue();
      expect(startCalls, 1); // no automatic re-prompt after cancellation

      // Explicit retry re-arms the flow.
      await service.retry();
      await pumpEventQueue();
      expect(startCalls, greaterThanOrEqualTo(2));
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
          installedVersion: () async => _installed('1.0.5', code: 5),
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
        installedVersion: () async => _installed('1.0.5', code: 5),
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
          installedVersion: () async => _installed('1.0.5', code: 5),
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
        installedVersion: () async => _installed('1.0.5', code: 5),
      );

      await service.initialize();

      expect(service.needsRetry, isTrue);
      expect(service.canEnterApp, isFalse);
    });

    test('cached mandatory policy still blocks during an outage', () async {
      final first = _service(
        fetchConfig: () async => _policyData(minimum: '2.0.0'),
        installedVersion: () async => _installed('1.0.5', code: 5),
      );
      await first.initialize();
      expect(first.isGateRequired, isTrue);

      final offline = _service(
        fetchConfig: () async => throw Exception('offline'),
        installedVersion: () async => _installed('1.0.5', code: 5),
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
          installedVersion: () async => _installed('1.1.0', code: 11),
          clock: () => DateTime.utc(2026, 10, 1),
        );
        await first.initialize();
        expect(first.canEnterApp, isTrue);

        final offline = _service(
          fetchConfig: () async => throw Exception('offline'),
          installedVersion: () async => _installed('1.1.0', code: 11),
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
        var installed = _installed('1.0.5', code: 5);
        final service = _service(
          fetchConfig: () async => _policyData(minimum: '2.0.0'),
          installedVersion: () async => installed,
        );

        await service.initialize();
        expect(service.canEnterApp, isFalse);

        installed = _installed('2.0.0', code: 20);
        await service.refreshOnResume();

        expect(service.isGateRequired, isFalse);
        expect(service.canEnterApp, isTrue);
      },
    );

    test('returning from the store without updating keeps the gate', () async {
      final service = _service(
        fetchConfig: () async => _policyData(minimum: '2.0.0'),
        installedVersion: () async => _installed('1.0.5', code: 5),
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
    testWidgets(
      'blocks Android back navigation and has no dismiss action',
      (tester) async {
        final service = _service(
          fetchConfig: () async => _policyData(minimum: '2.0.0'),
          installedVersion: () async => _installed('1.0.5', code: 5),
        );
        await service.initialize();
        await tester.pump();

        await tester.pumpWidget(
          MaterialApp(home: UpdateGateScreen(service: service)),
        );
        expect(find.text('A New Version Is Available'), findsOneWidget);
        expect(find.text('Later'), findsNothing);
        expect(find.text('Skip'), findsNothing);

        await tester.binding.handlePopRoute();
        await tester.pump();

        expect(find.text('A New Version Is Available'), findsOneWidget);
        expect(service.canEnterApp, isFalse);
      },
    );

    testWidgets('shows a clear error when the store cannot be opened', (
      tester,
    ) async {
      final service = _service(
        fetchConfig: () async => _policyData(minimum: '2.0.0'),
        installedVersion: () async => _installed('1.0.5', code: 5),
        launchStore: (_) async => false,
      );
        await service.initialize();
        await tester.pump();

        await tester.pumpWidget(
          MaterialApp(home: UpdateGateScreen(service: service)),
        );
        await tester.tap(find.text('Update Now'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(find.textContaining('Could not open Google Play'), findsOneWidget);
      expect(service.canEnterApp, isFalse);
    });

    testWidgets('shows Retry only while Play has no update yet', (tester) async {
      final service = _service(
        fetchConfig: () async => _policyData(minCode: 10),
        installedVersion: () async => _installed('1.0.9', code: 9),
        playCheck: () async => _playNotAvailable,
        playStart: () async => PlayStartOutcome.failed,
      );
      await service.initialize();
      await tester.pump();
      expect(service.playPhase, PlayGatePhase.notYetAvailable);

      await tester.pumpWidget(
        MaterialApp(home: UpdateGateScreen(service: service)),
      );

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Update Now'), findsNothing);
      expect(
        find.textContaining('not available on Google Play yet'),
        findsOneWidget,
      );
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
        installedVersion: () async => _installed('1.0.5', code: 5),
      );
      await service.initialize();
      await tester.pump();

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
      expect(find.text('A New Version Is Available'), findsOneWidget);
    });
  });
}
