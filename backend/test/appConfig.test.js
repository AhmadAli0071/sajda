import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  FALLBACK_PLAY_STORE_URL,
  buildAppConfig,
  isTrustedStoreUrl,
  isValidVersion,
  parseBoolean,
  parseVersionCode,
} from '../backend/services/appConfigService.js';

test('defaults are safe and preserve the legacy shape', () => {
  const config = buildAppConfig({});

  assert.equal(config.minimum_supported_version, '0.0.0');
  assert.equal(config.min_required_version, '0.0.0');
  assert.equal(config.latest_version, '');
  assert.equal(config.force_update, false);
  assert.equal(config.store_url, FALLBACK_PLAY_STORE_URL);
  assert.equal(config.play_store_url, FALLBACK_PLAY_STORE_URL);
  assert.equal(config.update_message, '');
  assert.equal(config.release_notes, '');
});

test('current policy fields are emitted with legacy aliases', () => {
  const config = buildAppConfig({
    MINIMUM_SUPPORTED_VERSION: '1.0.6',
    LATEST_VERSION: '1.1.0',
    FORCE_UPDATE: 'true',
    STORE_URL:
      'https://play.google.com/store/apps/details?id=com.sajda.dataplus',
    UPDATE_MESSAGE: 'Security fixes',
    POLICY_VERSION: '2026-10-28-1',
  });

  assert.equal(config.minimum_supported_version, '1.0.6');
  assert.equal(config.min_required_version, '1.0.6');
  assert.equal(config.latest_version, '1.1.0');
  assert.equal(config.force_update, true);
  assert.equal(config.update_message, 'Security fixes');
  assert.equal(config.release_notes, 'Security fixes');
  assert.equal(config.policy_version, '2026-10-28-1');
});

test('legacy environment names still work during migration', () => {
  const config = buildAppConfig({
    MIN_REQUIRED_VERSION: '1.0.4',
    PLAY_STORE_URL:
      'https://play.google.com/store/apps/details?id=com.sajda.dataplus',
    RELEASE_NOTES: 'Legacy message',
  });

  assert.equal(config.minimum_supported_version, '1.0.4');
  assert.equal(config.min_required_version, '1.0.4');
  assert.equal(config.release_notes, 'Legacy message');
  assert.equal(config.update_message, 'Legacy message');
});

test('malformed versions cannot force an update', () => {
  const config = buildAppConfig({
    MINIMUM_SUPPORTED_VERSION: 'not-a-version',
    LATEST_VERSION: '1.0.x',
    FORCE_UPDATE: 'true',
  });

  assert.equal(config.minimum_supported_version, '0.0.0');
  assert.equal(config.latest_version, '');
  assert.equal(config.force_update, true);
});

test('untrusted store URLs fall back to the official listing', () => {
  const config = buildAppConfig({
    STORE_URL: 'https://evil.example/update.apk',
  });

  assert.equal(config.store_url, FALLBACK_PLAY_STORE_URL);
  assert.equal(isTrustedStoreUrl(config.store_url), true);
  assert.equal(isTrustedStoreUrl('http://play.google.com/store/apps'), false);
});

test('version and boolean parsers are strict', () => {
  assert.equal(isValidVersion('1.0.5+6'), true);
  assert.equal(isValidVersion('1.2.10'), true);
  assert.equal(isValidVersion('1.2.x'), false);
  assert.equal(parseBoolean('yes'), true);
  assert.equal(parseBoolean('TRUE'), true);
  assert.equal(parseBoolean('0'), false);
  assert.equal(parseBoolean(undefined), false);
});

test('versionCode parser accepts integers only, in Play range', () => {
  assert.equal(parseVersionCode('9'), 9);
  assert.equal(parseVersionCode(10), 10);
  assert.equal(parseVersionCode('0'), 0);
  assert.equal(parseVersionCode('2100000000'), 2100000000);
  assert.equal(parseVersionCode('2100000001'), null);
  assert.equal(parseVersionCode('-1'), null);
  assert.equal(parseVersionCode('10.5'), null);
  assert.equal(parseVersionCode('10x'), null);
  assert.equal(parseVersionCode(''), null);
  assert.equal(parseVersionCode(undefined), null);
  assert.equal(parseVersionCode(null), null);
});

test('versionCode policy is emitted as integers alongside legacy fields', () => {
  const config = buildAppConfig({
    MINIMUM_SUPPORTED_VERSION_CODE: '10',
    LATEST_VERSION_CODE: '10',
    LATEST_VERSION_NAME: '1.0.9',
    FORCE_UPDATE: 'true',
    UPDATE_MESSAGE: 'A new version of Sajda is available.',
    POLICY_VERSION: '2',
  });

  assert.equal(config.minimumSupportedVersionCode, 10);
  assert.equal(config.latestVersionCode, 10);
  assert.equal(config.latestVersionName, '1.0.9');
  assert.equal(config.forceUpdate, true);
  assert.equal(config.force_update, true);
  assert.equal(config.updateMessage, 'A new version of Sajda is available.');
  assert.equal(config.playStoreUrl, FALLBACK_PLAY_STORE_URL);
  assert.equal(config.policyVersion, 2);
  assert.equal(config.policy_version, '2');
  // Old builds gate below the forced latest release too.
  assert.equal(config.minimum_supported_version, '1.0.9');
  assert.equal(config.latest_version, '1.0.9');
});

test('malformed versionCode values are sanitized to null, never a mandate', () => {
  const warnings = [];
  const config = buildAppConfig(
    {
      MINIMUM_SUPPORTED_VERSION_CODE: 'ten',
      LATEST_VERSION_CODE: '10.5',
      FORCE_UPDATE: 'false',
    },
    { onWarning: (message) => warnings.push(message) },
  );

  assert.equal(config.minimumSupportedVersionCode, null);
  assert.equal(config.latestVersionCode, null);
  assert.equal(config.forceUpdate, false);
  assert.equal(warnings.length, 2);
});

test('an explicit legacy minimum wins over the forced-policy echo', () => {
  const config = buildAppConfig({
    MINIMUM_SUPPORTED_VERSION_CODE: '10',
    MINIMUM_SUPPORTED_VERSION: '1.0.8',
    LATEST_VERSION_CODE: '11',
    LATEST_VERSION_NAME: '1.0.9',
    FORCE_UPDATE: 'true',
  });

  assert.equal(config.minimum_supported_version, '1.0.8');
  assert.equal(config.minimumSupportedVersionCode, 10);
});

test('versionCode-only policy leaves the legacy minimum at 0.0.0 when not forced', () => {
  const config = buildAppConfig({
    MINIMUM_SUPPORTED_VERSION_CODE: '10',
    LATEST_VERSION_CODE: '10',
    LATEST_VERSION_NAME: '1.0.9',
    FORCE_UPDATE: 'false',
  });

  assert.equal(config.minimumSupportedVersionCode, 10);
  assert.equal(config.minimum_supported_version, '0.0.0');
  assert.equal(config.latest_version, '1.0.9');
});

test('non-numeric POLICY_VERSION is not emitted as a number', () => {
  const config = buildAppConfig({ POLICY_VERSION: '2026-10-28-1' });
  assert.equal(config.policyVersion, null);
  assert.equal(config.policy_version, '2026-10-28-1');

  const numeric = buildAppConfig({ POLICY_VERSION: '7' });
  assert.equal(numeric.policyVersion, 7);
});

test('legacy LATEST_VERSION still feeds the name field for old backends', () => {
  const config = buildAppConfig({ LATEST_VERSION: '1.1.0' });
  assert.equal(config.latestVersionName, '1.1.0');
  assert.equal(config.latest_version, '1.1.0');
  assert.equal(config.latestVersionCode, null);
});
