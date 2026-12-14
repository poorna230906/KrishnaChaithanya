# Security Test Results

> **Status Legend:** `PASS` (verified statically in code/config), `FAIL`, `REQUIRES MANUAL VERIFICATION` (requires live Supabase DB / runtime test accounts), `NOT TESTED`.

| Test ID | Test Name | Expected Result | Actual Result | Status | Evidence |
| :--- | :--- | :--- | :--- | :--- | :--- |
| ADM-01 | Unauthenticated admin route access | Redirected to `/login` | GoRouter redirects when `profile == null` | PASS (Static) | `lib/app/router.dart` L142–L151 |
| ADM-02 | Direct admin route URL access | Blocked for non-admin | Guard checks `location.startsWith('/admin') && !profile.isAdmin` | PASS (Static) | `lib/app/router.dart` L173–L175 |
| ADM-03 | Teacher accessing admin features | Blocked on UI & DB | Blocked by router + `is_admin()` RLS | REQUIRES MANUAL VERIFICATION | Live test with teacher account needed |
| ADM-04 | Unauthorized admin API (`create-teacher`) | `401`/`403` | Verifies JWT + `role == 'admin'` + `is_active` | PASS (Static) | `supabase/functions/create-teacher/index.ts` L43–L85 |
| ADM-05 | Role self-escalation via signup metadata | Ignored / forced to `'teacher'` | Was vulnerable; fixed in `002_functions.sql` & `009_security_hardening.sql` | REQUIRES MANUAL VERIFICATION | Deploy `009_security_hardening.sql` & retest |
| AUTH-01 | Incorrect password handling | Friendly error shown | Shows `Invalid email or password` inline & SnackBar | PASS (Static) | `login_screen.dart` + `error_handler.dart` |
| AUTH-03 | Empty credential validation | Blocked by form validator | Validators reject empty email/password | PASS (Static) | `login_screen.dart` |
| AUTH-04 | Login rate limiting | Throttled by Supabase Auth | Handled by Supabase Auth service | REQUIRES MANUAL VERIFICATION | Verify in Supabase Dashboard |
| AUTH-08 | Logout clears local cache | Cached student/class data wiped | Fixed: `clearUserCache()` called in `AuthNotifier.logout()` | PASS (Static) | `auth_provider.dart` L72–L78 |
| DB-01 | Unauthorized DB access (anon) | Blocked by RLS | RLS enabled on all core & AI tables | REQUIRES MANUAL VERIFICATION | Verify live policies in Supabase |
| DB-03 | Cross-teacher class/student access | Blocked by RLS & app filter | `teacher_has_class_access()` + Dart user ID filter | PASS (Static) | `003_rls.sql`, `attendance_repository.dart` |
| DB-07 | Teacher self-sharing AI content | Blocked by RLS | Fixed: `AND is_shared = false` added | REQUIRES MANUAL VERIFICATION | Deploy `009_security_hardening.sql` |
| DB-11 | Unauthenticated `missing-attendance-check` | `401` | Was vulnerable; fixed with secret/admin check | REQUIRES MANUAL VERIFICATION | Deploy Edge Function |
| DB-12 | Service-role key in client code | Not present in `lib/` | Verified 0 occurrences in `lib/` | PASS (Static) | PowerShell grep scan of `lib/` |
| API-01 | Unauthenticated Edge Function calls | `401` | Verified on `create-teacher`, `generate-content`, `missing-attendance-check` | PASS (Static) | Edge Function `index.ts` files |
| API-08 | Mass assignment on `create-teacher` | Cannot assign `'admin'` | Fixed: rejects `role == 'admin'` with `403` | PASS (Static) | `create-teacher/index.ts` |
| API-10 | CORS restriction | Configurable `ALLOWED_ORIGIN` | Added `ALLOWED_ORIGIN` env var support | REQUIRES MANUAL VERIFICATION | Set env var in Supabase |
| API-12 | Generic HTTP 500 errors | No raw internal stack/error | Fixed on `create-teacher` & `missing-attendance-check` | PASS (Static) | Edge Function `index.ts` files |
| STU-08 | Local cache after logout | Cleared on logout | Fixed via `clearUserCache()` | PASS (Static) | `app_local_database_io.dart` & `_web.dart` |
| ATT-06 | Backdating/future-dating attendance | Blocked by RLS | Fixed in `restart_database.sql` & `009_security_hardening.sql` | REQUIRES MANUAL VERIFICATION | Deploy `009_security_hardening.sql` |
| FILE-10 | CSV formula injection | Prefixed with `'` | Fixed via `_sanitizeCell()` | PASS (Static) | `csv_export_service.dart` |
| PLAT-01 | Android Auto Backup disabled | `android:allowBackup="false"` | Added to `AndroidManifest.xml` | PASS (Static) | `android/app/src/main/AndroidManifest.xml` |
| BUILD-01 | Full `flutter test` / `flutter build` | Pass | Not executed in this turn (Android SDK absent; analyzer timed out earlier) | NOT TESTED | Run locally after deploy |
