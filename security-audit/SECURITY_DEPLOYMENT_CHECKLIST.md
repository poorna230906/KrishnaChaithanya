# Security Deployment Checklist

Use this checklist before deploying `slkc_app` to production.

---

## 1. Required Environment Variables & Secrets
- **Flutter Build / Runtime:**
  - Supply `SUPABASE_URL` and `SUPABASE_ANON_KEY` either at runtime in `ApiKeySetupScreen` or via `--dart-define`:
    ```powershell
    flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_KEY
    ```
- **Supabase Edge Function Secrets (Dashboard → Project Settings → Edge Functions → Secrets):**
  - `GROQ_API_KEY`
  - `GEMINI_API_KEY`
  - `OPENROUTER_API_KEY`
  - `CRON_SECRET` *(new — generate a strong random secret for `missing-attendance-check`)*
  - `ALLOWED_ORIGIN` *(new — set to your hosted web app origin, e.g. `https://your-domain.com`)*

## 2. Credentials That Need Rotation
- [ ] Change the password for `admin@school.com` immediately.
- [ ] Change default passwords for all active teacher and staff accounts.
- [ ] Never commit `test_api_key.local.txt` or `login_pass.md` (both are now in `.gitignore`).
- [ ] If the GitHub repository is public, rewrite history or create a clean repo without `login_pass.md` / seed passwords.

## 3. Database Configuration Changes
- [ ] Open **Supabase Dashboard → SQL Editor** and run `supabase/migrations/009_security_hardening.sql`.
- [ ] Verify RLS is enabled on every table (`profiles`, `classes`, `students`, `attendance`, `attendance_log`, `holidays`, `settings`, `substitute_assignments`, `notifications`, `teacher_attendance`, `ai_content`, `ai_usage_log`, `ai_teaching_quotas`).

## 4. Supabase Auth & Edge Function Settings
- [ ] **Disable Public Sign-Up:** Supabase Dashboard → Authentication → Providers → Email → disable "Allow new users to sign up" so only Admins can create accounts via `create-teacher`.
- [ ] **Enable Password Protection / Rate Limits:** Verify Auth rate limits and strong minimum password length in Supabase Auth settings.
- [ ] **Redeploy Edge Functions:**
  - `create-teacher`
  - `missing-attendance-check` (configure your cron job to send header `x-cron-secret: <CRON_SECRET>`)
  - `generate-content`

## 5. Build & Platform Precautions
- [ ] Confirm `android:allowBackup="false"` is present in `android/app/src/main/AndroidManifest.xml` (done).
- [ ] Build release binaries with `flutter build apk --release` (requires Android SDK) or `flutter build web --release`.
- [ ] Do not launch production Chrome with `--ignore-certificate-errors`.

## 6. Final Deployment Verification
- [ ] Test login with an Admin account, a Teacher account, and an invalid account.
- [ ] Verify a Teacher cannot access `/admin`, other teachers' classes, or `is_shared = true` updates.
- [ ] Verify calling `missing-attendance-check` without `x-cron-secret` returns `401`.
- [ ] Verify logging out clears cached student data on shared devices.
- [ ] Run `flutter analyze` and `flutter test` locally before shipping.
