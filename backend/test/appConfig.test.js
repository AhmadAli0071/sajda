import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  FALLBACK_PLAY_STORE_URL,
  buildAppConfig,
  isTrustedStoreUrl,
  isValidVersion,
  parseBoolean,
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
