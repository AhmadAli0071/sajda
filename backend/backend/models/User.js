import mongoose from 'mongoose';

const userSchema = new mongoose.Schema({
  displayName: { type: String, required: true, trim: true, maxlength: 100 },
  timezone: { type: String, default: 'Asia/Karachi' },
  fajrMinutes: { type: Number, default: null, min: 60, max: 600 },
  city: { type: String, default: '' },
  country: { type: String, default: '' },
  deviceId: { type: String, unique: true, sparse: true, index: true },
  // Firebase passwordless (magic link) identity. Streak data is bound to
  // the User doc these fields resolve to, so it survives reinstalls:
  // new device -> same email -> same firebaseUid -> same user.
  email: { type: String, unique: true, sparse: true, lowercase: true, trim: true },
  firebaseUid: { type: String, unique: true, sparse: true, index: true },
  notificationsSeenAt: { type: Date }, // in-app streak notification read marker (v2 streak)
  // Optional, PRIVATE profile preference. Never serialized into group,
  // leaderboard, or member endpoints — used only to gate Grace Mode
  // eligibility on the user's own screens.
  gender: { type: String, enum: ['female', 'male', 'undisclosed'], default: 'undisclosed' },
  // Grace Mode (menstruation streak protection). Private: never returned to
  // other group members. `enabled` protects the SOLO streak without faking
  // completed prayers; protected calendar days live in GraceProtectedDay.
  graceMode: {
    enabled: { type: Boolean, default: false },
    activatedAt: { type: Date, default: null },
    deactivatedAt: { type: Date, default: null },
  },
}, { timestamps: true });

userSchema.index({ displayName: 1 });

export default mongoose.model('User', userSchema);
