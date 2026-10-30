import { Router } from 'express';
import { buildAppConfig } from '../services/appConfigService.js';

const router = Router();

// Public app-configuration endpoint — consulted at app launch.
//
// Operators change the policy by editing environment variables and
// redeploying; no app release is required:
//
//   MINIMUM_SUPPORTED_VERSION=2.1.0   # below this = mandatory gate
//   LATEST_VERSION=2.1.0              # newer than installed = soft nudge
//   FORCE_UPDATE=true                 # elevate LATEST_VERSION to mandatory
//   STORE_URL=https://play.google.com/store/apps/details?id=com.sajda.dataplus
//   UPDATE_MESSAGE="Faster Qibla compass and bug fixes"
//   POLICY_VERSION=2026-10-28-1       # optional audit/rollback marker
//
// Legacy names (MIN_REQUIRED_VERSION, PLAY_STORE_URL, RELEASE_NOTES) are
// still accepted so older app builds keep working during migration.
// buildAppConfig validates every value; bad input falls back to safe defaults
// instead of forcing an unexpected update or exposing an arbitrary URL.
router.get('/', (req, res) => {
  res.set('Cache-Control', 'no-store');
  res.json({
    success: true,
    data: buildAppConfig(process.env),
  });
});

export default router;
