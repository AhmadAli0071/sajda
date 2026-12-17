// Pure, DB-free version-policy builder for the public /api/app-config route.
//
// Keeping this endpoint independent from MongoDB is deliberate: the update
// gate must answer during a database outage. Operators control the policy by
// changing environment variables and restarting the process. Invalid values
// are sanitized here so a typo can never force an update or hand the app an
// unusable store link.
//
// Two policy layers are emitted:
//  1. versionCode fields (camelCase) — authoritative for current app builds.
//     Google Play keys every update decision off the integer versionCode.
//  2. legacy versionName fields (snake_case) — consumed by app builds that
//     predate versionCode support, and still read by the current build as a
//     fallback when no code floor is configured.
//
// Environment variables:
//   MINIMUM_SUPPORTED_VERSION_CODE  integer floor; below it = mandatory gate
//   LATEST_VERSION_CODE             newest known release (soft-update offer,
//                                   elevated to the floor by FORCE_UPDATE)
//   LATEST_VERSION_NAME             display name of LATEST_VERSION_CODE
//   FORCE_UPDATE                    true = LATEST_* becomes mandatory
//   UPDATE_MESSAGE                  operator message shown in the gate
//   POLICY_VERSION                  audit/rollback marker (numeric preferred)
//   STORE_URL                       trusted store listing
// Legacy (still supported): MINIMUM_SUPPORTED_VERSION, MIN_REQUIRED_VERSION,
// LATEST_VERSION, PLAY_STORE_URL, RELEASE_NOTES.

export const FALLBACK_PLAY_STORE_URL =
  'https://play.google.com/store/apps/details?id=com.sajda.dataplus';

const VERSION_PATTERN = /^\d{1,9}(?:\.\d{1,9}){0,3}(?:\+[0-9A-Za-z.-]+)?$/;
// Google Play rejects versionCodes above 2100000000.
const MAX_VERSION_CODE = 2100000000;
const TRUSTED_STORE_HOSTS = new Set([
  'play.google.com',
  'apps.apple.com',
  'itunes.apple.com',
]);

const text = (value) => String(value ?? '').trim();
const firstNonEmpty = (...values) => {
  for (const value of values) {
    const candidate = text(value);
    if (candidate) return candidate;
  }
  return '';
};

export const isValidVersion = (value) => VERSION_PATTERN.test(text(value));

/// Parses an integer versionCode. Returns null for missing, non-integer,
/// negative or out-of-range values — never a numeric coercion of garbage.
export const parseVersionCode = (value) => {
  const candidate = text(value);
  if (!/^\d{1,10}$/.test(candidate)) return null;
  const parsed = Number(candidate);
  if (!Number.isInteger(parsed) || parsed < 0 || parsed > MAX_VERSION_CODE) {
    return null;
  }
  return parsed;
};

export const parseBoolean = (value) => {
  const normalized = text(value).toLowerCase();
  return normalized === 'true' || normalized === '1' || normalized === 'yes';
};

export const isTrustedStoreUrl = (value) => {
  try {
    const url = new URL(text(value));
    return url.protocol === 'https:' && TRUSTED_STORE_HOSTS.has(url.hostname.toLowerCase());
  } catch {
    return false;
  }
};

const truncate = (value, max) => {
  const normalized = text(value);
  return normalized.length <= max ? normalized : normalized.slice(0, max);
};

/**
 * Builds the public app-config payload from environment variables.
 *
 * @param {object} env environment map (defaults to process.env)
 * @param {{ onWarning?: (message: string) => void }} [options] optional
 *   warning sink so the route can log sanitization decisions once.
 * @returns {object} policy payload
 */
export const buildAppConfig = (env = process.env, options = {}) => {
  const onWarning = options.onWarning ?? (() => {});

  // ---- versionCode policy (authoritative for current builds) ----
  const minCodeRaw = firstNonEmpty(env.MINIMUM_SUPPORTED_VERSION_CODE);
  let minimumSupportedVersionCode = null;
  if (minCodeRaw) {
    minimumSupportedVersionCode = parseVersionCode(minCodeRaw);
    if (minimumSupportedVersionCode === null) {
      onWarning(
        `ignoring invalid MINIMUM_SUPPORTED_VERSION_CODE "${minCodeRaw}" (expected integer 0..${MAX_VERSION_CODE})`,
      );
    }
  }

  const latestCodeRaw = firstNonEmpty(env.LATEST_VERSION_CODE);
  let latestVersionCode = null;
  if (latestCodeRaw) {
    latestVersionCode = parseVersionCode(latestCodeRaw);
    if (latestVersionCode === null) {
      onWarning(
        `ignoring invalid LATEST_VERSION_CODE "${latestCodeRaw}" (expected integer 0..${MAX_VERSION_CODE})`,
      );
    }
  }

  const forceUpdate = parseBoolean(env.FORCE_UPDATE);

  // ---- versionName fields (display + legacy clients) ----
  const minimumCandidate = firstNonEmpty(
    env.MINIMUM_SUPPORTED_VERSION,
    env.MIN_REQUIRED_VERSION,
  );
  let minimum = '0.0.0';
  if (minimumCandidate) {
    if (isValidVersion(minimumCandidate)) {
      minimum = minimumCandidate;
    } else {
      onWarning(
        `ignoring invalid MINIMUM_SUPPORTED_VERSION "${minimumCandidate}"`,
      );
    }
  }

  const latestNameCandidate = firstNonEmpty(
    env.LATEST_VERSION_NAME,
    env.LATEST_VERSION,
  );
  let latestVersionName = '';
  if (latestNameCandidate) {
    if (isValidVersion(latestNameCandidate) && latestNameCandidate !== '0.0.0') {
      latestVersionName = latestNameCandidate;
    } else {
      onWarning(`ignoring invalid LATEST_VERSION_NAME "${latestNameCandidate}"`);
    }
  }

  // Legacy echo for app builds that only understand versionName fields:
  // an explicit legacy minimum always wins; otherwise a forced policy
  // echoes the latest version name so old builds below the mandatory
  // release gate as well. Correct only when versionName is bumped together
  // with versionCode on every release (documented in the deployment guide).
  let legacyMinimum = minimum;
  if (legacyMinimum === '0.0.0' && forceUpdate && latestVersionName) {
    legacyMinimum = latestVersionName;
  }

  const storeCandidate = firstNonEmpty(env.STORE_URL, env.PLAY_STORE_URL);
  const storeUrl = isTrustedStoreUrl(storeCandidate)
    ? storeCandidate
    : FALLBACK_PLAY_STORE_URL;
  if (storeCandidate && !isTrustedStoreUrl(storeCandidate)) {
    onWarning(`ignoring untrusted STORE_URL "${storeCandidate}"`);
  }

  const appStoreCandidate = firstNonEmpty(env.APP_STORE_URL);
  const appStoreUrl = isTrustedStoreUrl(appStoreCandidate)
    ? appStoreCandidate
    : '';

  const message = truncate(
    firstNonEmpty(env.UPDATE_MESSAGE, env.RELEASE_NOTES),
    600,
  );
  const policyVersion = truncate(env.POLICY_VERSION, 64);
  const policyVersionNumber = /^\d{1,9}$/.test(policyVersion)
    ? Number(policyVersion)
    : null;

  return {
    // versionCode policy — authoritative for current app builds.
    minimumSupportedVersionCode,
    latestVersionCode,
    latestVersionName,
    forceUpdate,
    updateMessage: message,
    playStoreUrl: storeUrl,
    policyVersion: policyVersionNumber,

    // Legacy/current snake_case fields (older builds + existing clients).
    minimum_supported_version: legacyMinimum,
    latest_version: latestVersionName,
    store_url: storeUrl,
    force_update: forceUpdate,
    update_message: message,
    policy_version: policyVersion,
    min_required_version: legacyMinimum,
    release_notes: message,
    play_store_url: storeUrl,
    app_store_url: appStoreUrl,
  };
};
