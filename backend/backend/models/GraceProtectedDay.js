import mongoose from 'mongoose';

// Grace Mode protected days.
//
// One row per (user, calendar day) for every day the user's SOLO streak was
// protected while Grace Mode was active. These days are deliberately kept
// SEPARATE from SoloDailyProgress: no fake completed-prayer rows are ever
// written. The streak derivation (currentRunFromDaysWithGrace) treats a
// protected day as NEUTRAL — it neither breaks nor extends the run — so the
// streak survives the protected period and resumes normally afterwards.
//
// Private by construction: this collection is only ever queried by the owning
// user's own endpoints and is never joined into group / leaderboard / member
// responses.
const graceProtectedDaySchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    dateKey: { type: String, required: true }, // YYYY-MM-DD in the user's timezone
    timezone: { type: String, default: 'Asia/Karachi' },
  },
  { timestamps: true },
);

// Idempotent: activating twice (or retrying) for the same day is a no-op.
graceProtectedDaySchema.index({ userId: 1, dateKey: 1 }, { unique: true });

export default mongoose.model('GraceProtectedDay', graceProtectedDaySchema);