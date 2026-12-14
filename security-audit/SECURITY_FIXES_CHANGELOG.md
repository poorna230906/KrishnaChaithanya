# Security Fixes Changelog

Detailed before-and-after record of every security modification made during this audit.

---

### 1. `supabase/migrations/002_functions.sql` (VULN-01 — Critical)
- **Original Issue:** `handle_new_user()` inserted `COALESCE(NEW.raw_user_meta_data ->> 'role', 'teacher')`, trusting client-supplied signup metadata.
- **Change Implemented:** Hardcoded default role to `'teacher'`.
- **New Behaviour:** All newly created `auth.users` default to `'teacher'`; only server-side `service_role` calls (e.g., `create-teacher`) can set another non-admin staff role.
- **Verification Status:** Verified in SQL source; **deploy pending** on live Supabase DB via `009_security_hardening.sql`.

### 2. `supabase/functions/missing-attendance-check/index.ts` (VULN-02 — Critical)
- **Original Issue:** No authentication check before using `service_role` to query tables and insert notifications.
- **Change Implemented:** Added authentication gate requiring `x-cron-secret` matching `CRON_SECRET`, `Authorization: Bearer <service_role>`, or an active Admin JWT. Added configurable `ALLOWED_ORIGIN` and generic HTTP 500 error response.
- **New Behaviour:** Unauthenticated requests receive `401 Unauthorized`; non-admin authenticated users receive `403 Forbidden`.
- **Verification Status:** Verified in TypeScript source; **deploy pending**.

### 3. `supabase/functions/create-teacher/index.ts` (VULN-05 — High)
- **Original Issue:** Accepted unvalidated `email`, `password`, and arbitrary `role` (including `'admin'`), and returned raw `err.message` on HTTP 500.
- **Change Implemented:** Added email regex validation, minimum 8-char password check, explicit rejection of `role === 'admin'` (`403`), server-side `profiles.role` update after `createUser()`, `ALLOWED_ORIGIN` CORS support, and generic HTTP 500 message.
- **New Behaviour:** Only valid non-admin staff accounts can be created by an authenticated Admin.
- **Verification Status:** Verified in TypeScript source; **deploy pending**.

### 4. `supabase/migrations/006_ai_teaching_tools.sql` (VULN-06 — Medium)
- **Original Issue:** `teacher_update_ai_content` `WITH CHECK` omitted `is_shared = false`, allowing teachers to publish their own materials globally.
- **Change Implemented:** Added `AND is_shared = false` to `WITH CHECK`.
- **Verification Status:** Verified in SQL source; **deploy pending** via `009_security_hardening.sql`.

### 5. `supabase/restart_database.sql` (VULN-08 — Medium)
- **Original Issue:** `teacher_insert_attendance` and `teacher_update_attendance` omitted `AND date = school_today()`.
- **Change Implemented:** Added `AND date = school_today()` to both policies.
- **Verification Status:** Verified in SQL source; **deploy pending** via `009_security_hardening.sql`.

### 6. `supabase/migrations/009_security_hardening.sql` (New Additive Migration)
- **Purpose:** Non-destructive migration bundling fixes for VULN-01, VULN-06, VULN-07 (`trg_enforce_notification_update_scope` restricting non-admin updates strictly to `is_read`), and VULN-08 for easy execution in the Supabase SQL Editor.
- **Verification Status:** File created; **manual execution in Supabase SQL Editor pending**.

### 7. `lib/features/reports/data/services/csv_export_service.dart` (VULN-09 — Medium)
- **Original Issue:** String cells were written verbatim to CSV, allowing spreadsheet formula injection (CWE-1236).
- **Change Implemented:** Added `_sanitizeCell()` prefixing values starting with `=`, `+`, `-`, `@`, `\t`, or `\r` with `'`.
- **Verification Status:** Verified in Dart source.

### 8. `lib/features/sync/data/local/app_local_database_io.dart` & `app_local_database_web.dart` (VULN-03 — High)
- **Original Issue:** No method to wipe cached student/class/attendance tables on logout.
- **Change Implemented:** Added `clearUserCache()` clearing `cached_classes`, `cached_students`, `cached_attendance`, and `teacher_attendance`.
- **Verification Status:** Verified in Dart source.

### 9. `lib/features/auth/presentation/providers/auth_provider.dart` (VULN-03 — High)
- **Original Issue:** `logout()` signed out of Supabase without clearing local cache.
- **Change Implemented:** Called `ref.read(localDatabaseProvider).clearUserCache()` prior to `_repository.signOut()`.
- **Verification Status:** Verified in Dart source.

### 10. `android/app/src/main/AndroidManifest.xml` (VULN-11 — Low)
- **Original Issue:** Missing `android:allowBackup="false"`, allowing Android Auto Backup to include local SQLite data.
- **Change Implemented:** Added `android:allowBackup="false"` and explicit `android.permission.INTERNET`.
- **Verification Status:** Verified in XML source.

### 11. `lib/core/supabase/supabase_config.dart` & `lib/features/auth/presentation/screens/api_key_setup_screen.dart` & `lib/main.dart` (VULN-12 — Info)
- **Original Issue:** Hardcoded Supabase URL and publishable key in `supabase_config.dart`; `debugPrint` ran in release mode.
- **Change Implemented:** Removed hardcoded credentials, added runtime `ApiKeySetupScreen`, and guarded `debugPrint` with `if (kDebugMode)`. Backed up previous credentials to gitignored `test_api_key.local.txt`.
- **Verification Status:** Verified via regex scan (0 matches for hardcoded key/URL in `lib/`).

### 12. `supabase/functions/generate-content/index.ts` (VULN-10 — Low)
- **Original Issue:** Hardcoded wildcard CORS (`*`) and returned raw `(err as Error).message` (including internal AI provider failure details) in HTTP 500 responses.
- **Change Implemented:** Added `ALLOWED_ORIGIN` env var support for CORS headers and replaced the raw HTTP 500 error body with a generic message (`AI generation is temporarily unavailable. Please try again in a few moments.`). Detailed error logging stays server-side via `console.error`.
- **Verification Status:** Verified in TypeScript source; **deploy pending**.
