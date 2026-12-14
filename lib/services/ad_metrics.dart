import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Lightweight, dependency-free ad event recorder.
///
/// Every request, load result, show attempt, impression and disposal is
/// written as one greppable `key=value` line so the gap between AdMob's
/// "Requests" and "Impressions" columns can be reconciled against the code
/// instead of guessed at.
///
/// Read the numbers either from logcat (`adb logcat | grep "\[Ads\]"`) or
/// from [summary] after a session.
class AdMetrics {
  AdMetrics._();
  static final AdMetrics instance = AdMetrics._();

  static const String prefix = '[Ads]';

  final Map<String, int> _counters = <String, int>{};
  final List<String> _recent = <String>[];

  /// Cap so a long session can never grow the buffer without bound.
  static const int _maxRecent = 500;

  int _seq = 0;

  /// Monotonic event id — lets you correlate request → load → show →
  /// impression for a single ad object across log lines.
  int get seq => _seq;

  /// Snapshot of every counter, for the final report.
  Map<String, int> get counters => Map<String, int>.unmodifiable(_counters);

  /// The last [_maxRecent] raw log lines.
  List<String> get recent => List<String>.unmodifiable(_recent);

  int count(String event) => _counters[event] ?? 0;

  /// Increment [event] without printing.
  void bump(String event, [int by = 1]) {
    _counters[event] = (count(event)) + by;
  }

  /// Record and print one event.
  ///
  /// Fields are rendered as ` key=value` so the output is trivially greppable
  /// and parseable. `debugPrint` deliberately runs in release mode too —
  /// these numbers are only useful from a real device session.
  void log(String event, {Map<String, Object?> fields = const <String, Object?>{}}) {
    bump(event);
    final seq = ++_seq;
    final buf = StringBuffer('$prefix $event seq=$seq');
    fields.forEach((String k, Object? v) => buf.write(' $k=$v'));
    final line = buf.toString();
    if (_recent.length >= _maxRecent) _recent.removeAt(0);
    _recent.add(line);
    debugPrint(line);
  }

  /// Classify a load failure so a no-fill (AdMob error 3) is distinguishable
  /// from a network / invalid-request / app-id problem in the totals.
  static String classifyLoadError(LoadAdError error) => classifyCode(error.code);

  static String classifyCode(int code) {
    switch (code) {
      case 1:
        return 'internal';
      case 2:
        return 'invalid_request';
      case 3:
        return 'no_fill';
      case 4:
        return 'network';
      case 5:
        return 'app_id_missing';
      default:
        return 'other_$code';
    }
  }

  /// One-shot dump of every counter.
  ///
  /// Compare `banner_load_start` / `interstitial_load_start` against
  /// `*_impression` to reproduce the AdMob fill-rate math locally.
  String summary() {
    final keys = _counters.keys.toList()..sort();
    final buf = StringBuffer('$prefix summary');
    for (final String k in keys) {
      buf.write(' $k=${_counters[k]}');
    }
    return buf.toString();
  }

  /// Clear counters (used by tests / between measurement windows).
  void reset() {
    _counters.clear();
    _recent.clear();
    _seq = 0;
  }
}
