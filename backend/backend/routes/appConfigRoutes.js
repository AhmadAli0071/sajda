import { Router } from 'express';
import { buildAppConfig } from '../services/appConfigService.js';

const router = Router();

// Public app-configuration endpoint — consulted at app launch.
//
// Operators change the policy by editing environment variables and
// restarting the process; no app release is required:
//
//   # versionCode policy (authoritative for current builds)
//   MINIMUM_SUPPORTED_VERSION_CODE=10  # below this build = mandatory gate
//   LATEST_VERSION_CODE=10             # newest known release
//   LATEST_VERSION_NAME=1.0.9          # display name of that release
//   FORCE_UPDATE=true                  # elevate LATEST_* to mandatory
//   UPDATE_MESSAGE="Bug fixes and improvements"
//   POLICY_VERSION=2                   # audit/rollback marker
//
//   # legacy versionName policy (older builds; still supported)
//   MINIMUM_SUPPORTED_VERSION=0.0.0
//   LATEST_VERSION=
//   STORE_URL=https://play.google.com/store/apps/details?id=com.sajda.dataplus
//
// NEVER activate MINIMUM_SUPPORTED_VERSION_CODE above a versionCode that is
// actually published and available to production users — every older install
// would be locked out. Roll back by clearing the variable and restarting.
//
// buildAppConfig validates every value; bad input falls back to safe defaults
// instead of forcing an update or exposing an arbitrary URL. The endpoint
// stays public, DB-free and secret-free so the gate answers during a
// database outage.
let lastLoggedPolicy = null;

router.get('/', (req, res) => {
  const warnings = [];
  const data = buildAppConfig(process.env, {
    onWarning: (message) => warnings.push(message),
  });

  res.set('Cache-Control', 'no-store');
  res.json({
    success: true,
    data,
  });

  // Log the active policy once per change (not per request) so operators
  // can confirm what the fleet is being told without drowning PM2 logs.
  const summary = JSON.stringify({
    minimumSupportedVersionCode: data.minimumSupportedVersionCode,
    latestVersionCode: data.latestVersionCode,
    latestVersionName: data.latestVersionName,
    forceUpdate: data.forceUpdate,
    policyVersion: data.policyVersion,
    legacyMinimum: data.minimum_supported_version,
  });
  if (summary !== lastLoggedPolicy) {
    lastLoggedPolicy = summary;
    console.log(`[app-config] active policy: ${summary}`);
    for (const warning of warnings) {
      console.warn(`[app-config] ${warning}`);
    }
  }
});

export default router;
