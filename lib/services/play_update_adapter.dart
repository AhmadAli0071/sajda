import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:in_app_update/in_app_update.dart';

/// What asking Google Play about update availability revealed.
enum PlaySupport {
  /// Play answered — update availability is trustworthy.
  supported,

  /// Play In-App Updates cannot run here (sideloaded install, missing
  /// Google Play services, non-Android). The caller must fall back to the
  /// custom gate + store listing. Never claim an update is installing.
  unsupported,

  /// The check itself failed (timeout, unexpected error). Transient — the
  /// caller exposes Retry.
  error,
}

class PlayUpdateStatus {
  const PlayUpdateStatus.unsupported([this.detail = ''])
    : support = PlaySupport.unsupported,
      updateAvailable = false,
      updateInProgress = false,
      immediateAllowed = false,
      availableVersionCode = null;

  const PlayUpdateStatus.error([this.detail = ''])
    : support = PlaySupport.error,
      updateAvailable = false,
      updateInProgress = false,
      immediateAllowed = false,
      availableVersionCode = null;

  const PlayUpdateStatus.ok({
    required this.updateAvailable,
    required this.updateInProgress,
    required this.immediateAllowed,
    this.availableVersionCode,
    this.detail = '',
  }) : support = PlaySupport.supported;

  final PlaySupport support;
  final bool updateAvailable;

  /// `UpdateAvailability.developerTriggeredUpdateInProgress` — a previous
  /// immediate flow was interrupted and must be resumed on app resume.
  final bool updateInProgress;
  final bool immediateAllowed;
  final int? availableVersionCode;
  final String detail;
}

enum PlayStartOutcome {
  /// Google's fullscreen immediate-update UI was handed control.
  started,

  /// The user declined/cancelled the update.
  denied,

  /// Play reported a failure starting the flow.
  failed,

  /// Play cannot run here — caller falls back to the store listing.
  unsupported,
}

/// Thin platform adapter over the official Google Play In-App Updates API
/// (`in_app_update` → `com.google.android.play:app-update`).
///
/// This class performs NO policy decisions — it only executes Play calls.
/// The single authoritative update flow lives in `VersionCheckService`.
///
/// IMMEDIATE updates only: mandatory updates must never use FLEXIBLE.
/// Play In-App Updates requires a Play-installed app; sideloaded installs
/// surface as [PlaySupport.unsupported].
class PlayUpdateAdapter {
  const PlayUpdateAdapter();

  static const Duration _timeout = Duration(seconds: 10);

  Future<PlayUpdateStatus> check() async {
    if (!Platform.isAndroid) {
      return const PlayUpdateStatus.unsupported('not-android');
    }
    try {
      final info = await InAppUpdate.checkForUpdate().timeout(_timeout);
      return PlayUpdateStatus.ok(
        updateAvailable:
            info.updateAvailability == UpdateAvailability.updateAvailable,
        updateInProgress:
            info.updateAvailability ==
            UpdateAvailability.developerTriggeredUpdateInProgress,
        immediateAllowed: info.immediateUpdateAllowed,
        availableVersionCode: info.availableVersionCode,
        detail: 'priority=${info.updatePriority}',
      );
    } on TimeoutException {
      return const PlayUpdateStatus.error('check-timeout');
    } on PlatformException catch (e) {
      // ERROR_API_NOT_AVAILABLE and friends: the app was not installed
      // through Google Play (or Play services are absent).
      return PlayUpdateStatus.unsupported(e.code);
    } catch (e) {
      return PlayUpdateStatus.error(e.runtimeType.toString());
    }
  }

  /// Starts (or resumes) Google's fullscreen IMMEDIATE update flow.
  /// The platform — not this app — performs the install and restart.
  Future<PlayStartOutcome> startImmediate() async {
    if (!Platform.isAndroid) return PlayStartOutcome.unsupported;
    try {
      final result = await InAppUpdate.performImmediateUpdate().timeout(
        const Duration(seconds: 30),
      );
      switch (result) {
        case AppUpdateResult.success:
          return PlayStartOutcome.started;
        case AppUpdateResult.userDeniedUpdate:
          return PlayStartOutcome.denied;
        case AppUpdateResult.inAppUpdateFailed:
          return PlayStartOutcome.failed;
      }
    } on TimeoutException {
      return PlayStartOutcome.failed;
    } on PlatformException catch (e) {
      if (e.code == 'USER_DENIED_UPDATE') return PlayStartOutcome.denied;
      if (e.code == 'ERROR_API_NOT_AVAILABLE') {
        return PlayStartOutcome.unsupported;
      }
      return PlayStartOutcome.failed;
    } catch (_) {
      return PlayStartOutcome.failed;
    }
  }
}
