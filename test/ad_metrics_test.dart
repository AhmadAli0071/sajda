import 'package:flutter_test/flutter_test.dart';
import 'package:sajda_dataplus/services/ad_metrics.dart';

void main() {
  group('AdMetrics.classifyCode', () {
    test('maps the AdMob load-error codes to stable reason names', () {
      expect(AdMetrics.classifyCode(1), 'internal');
      expect(AdMetrics.classifyCode(2), 'invalid_request');
      expect(AdMetrics.classifyCode(3), 'no_fill');
      expect(AdMetrics.classifyCode(4), 'network');
      expect(AdMetrics.classifyCode(5), 'app_id_missing');
    });

    test('falls back to a code-scoped name for unknown codes', () {
      expect(AdMetrics.classifyCode(7), 'other_7');
      expect(AdMetrics.classifyCode(-1), 'other_-1');
    });
  });

  group('AdMetrics counters', () {
    late AdMetrics metrics;

    setUp(() {
      metrics = AdMetrics.instance;
      metrics.reset();
    });

    test('reset() clears counters and the recent buffer', () {
      metrics.log('banner_load_start', fields: {'slot': 'radio'});
      metrics.log('banner_impression', fields: {'slot': 'radio'});
      expect(metrics.count('banner_load_start'), 1);
      expect(metrics.count('banner_impression'), 1);
      expect(metrics.recent, hasLength(2));

      metrics.reset();
      expect(metrics.counters, isEmpty);
      expect(metrics.recent, isEmpty);
      expect(metrics.count('banner_load_start'), 0);
    });

    test('summary() reports every counter as key=value', () {
      metrics
        ..bump('banner_load_start')
        ..bump('banner_load_start')
        ..bump('interstitial_impression');

      final String summary = metrics.summary();
      expect(summary, startsWith('[Ads] summary'));
      expect(summary, contains('banner_load_start=2'));
      expect(summary, contains('interstitial_impression=1'));
    });

    test('log() emits a greppable line carrying every field', () {
      metrics.log('interstitial_load_fail', fields: {
        'code': 3,
        'reason': 'no_fill',
        'msg': 'No fill.',
      });

      final String line = metrics.recent.single;
      expect(line, startsWith('[Ads] interstitial_load_fail seq=1'));
      expect(line, contains(' code=3'));
      expect(line, contains(' reason=no_fill'));
      expect(line, contains(' msg=No fill.'));
    });

    test('event sequence numbers increase monotonically', () {
      metrics.log('a');
      metrics.log('b');
      metrics.log('c');
      expect(
        metrics.recent.map((String l) => int.parse(l.split('seq=')[1])),
        [1, 2, 3],
      );
    });
  });
}
