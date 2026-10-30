// Pure, DB-free version-policy builder for the public /api/app-config route.
//
// Keeping this endpoint independent from MongoDB is deliberate: the update
// gate must answer during a database outage. Operators control the policy by
// changing environment variables in the hosting dashboard and redeploying.
// Invalid values are sanitized here so a typo can never force an update or
// hand the app an unusable store link.

export const FALLBACK_PLAY_STORE_URL =
  'https://play.google.com/store/apps/details?id=com.sajda.dataplus';

const VERSION_PATTERN = /^\d{1,9}(?:\.\d{1,9}){0,3}(?:\+[0-9A-Za-z.-]+)?$/;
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

export const buildAppConfig = (env = process.env) => {
  const minimumCandidate = firstNonEmpty(
    env.MINIMUM_SUPPORTED_VERSION,
    env.MIN_REQUIRED_VERSION,
  );
  const minimum =
    minimumCandidate && isValidVersion(minimumCandidate)
      ? minimumCandidate
      : '0.0.0';

  const latestCandidate = firstNonEmpty(env.LATEST_VERSION);
  const latest =
    latestCandidate && isValidVersion(latestCandidate) ? latestCandidate : '';

  const storeCandidate = firstNonEmpty(env.STORE_URL, env.PLAY_STORE_URL);
  const storeUrl = isTrustedStoreUrl(storeCandidate)
    ? storeCandidate
    : FALLBACK_PLAY_STORE_URL;

  const appStoreCandidate = firstNonEmpty(env.APP_STORE_URL);
  const appStoreUrl = isTrustedStoreUrl(appStoreCandidate)
    ? appStoreCandidate
    : '';

  const message = truncate(
    firstNonEmpty(env.UPDATE_MESSAGE, env.RELEASE_NOTES),
    600,
  );
  const policyVersion = truncate(env.POLICY_VERSION, 64);

  return {
    // Current schema.
    minimum_supported_version: minimum,
    latest_version: latest,
    store_url: storeUrl,
    force_update: parseBoolean(env.FORCE_UPDATE),
    update_message: message,
    policy_version: policyVersion,

    // Legacy fields kept until older app versions are retired.
    min_required_version: minimum,
    release_notes: message,
    play_store_url: storeUrl,
    app_store_url: appStoreUrl,
  };
};
