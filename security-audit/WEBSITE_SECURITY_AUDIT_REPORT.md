# Application Security Audit Report — Krishna Chaithanya (`slkc_app`)

**Audit Date:** 2026-12-12  
**Scope:** Full static source-code audit, configuration inspection, Supabase RLS & Edge Function review, offline sync review, and remediation.  
**Note on Verification:** This report reflects **verified static code and configuration inspection**. Live runtime/penetration tests against the remote Supabase project require manual execution with dedicated test accounts and are explicitly marked as `REQUIRES MANUAL VERIFICATION` or `NOT TESTED` in `SECURITY_TEST_RESULTS.md`.

---

## 1. Executive Summary

An end-to-end source-code security audit of the `slkc_app` Flutter + Supabase application identified **12 findings** across **2 Critical**, **3 High**, **4 Medium**, **2 Low**, and **1 Informational** items.

All code-level and migration-level fixes have been implemented directly in the repository (including a safe, non-destructive `009_security_hardening.sql` migration). Several items require **manual deployment or rotation** in the Supabase Dashboard (deploying updated Edge Functions, running `009_security_hardening.sql`, rotating seed passwords, and disabling public signup).

---

## 2. Project Architecture & Security-Sensitive Inventory

| Component | Technology / Location |
| :--- | :--- |
| Frontend | Flutter (Dart `^3.13.7`), Riverpod, GoRouter (`lib/app/router.dart`) |
| Backend / Auth | Supabase Auth (JWT), PostgreSQL with Row Level Security (`supabase/migrations/`) |
| Serverless Functions | Deno Edge Functions: `create-teacher`, `missing-attendance-check`, `generate-content` |
| Offline Storage | SQLite via `sqlite3` (`app_local_database_io.dart`) & in-memory (`app_local_database_web.dart`) |
| Export / Import | PDF (`pdf`, `printing`), CSV (`csv`, `share_plus`, `file_picker`) |
| AI Providers | Groq, Gemini, OpenRouter via `generate-content` (server-side API keys) |
| Platform Targets | Android, iOS, Web, Windows, macOS, Linux |

---

## 3. Vulnerability Register

| ID | Title | Severity | Component / File | Status |
| :--- | :--- | :--- | :--- | :--- |
| **VULN-01** | Privilege escalation via `handle_new_user()` trusting `raw_user_meta_data->>'role'` | **CRITICAL** | `supabase/migrations/002_functions.sql` (L124–L139) | Fixed in SQL & `009_security_hardening.sql` (Deploy Pending) |
| **VULN-02** | Unauthenticated `missing-attendance-check` Edge Function using `service_role` | **CRITICAL** | `supabase/functions/missing-attendance-check/index.ts` (L20–L29) | Fixed in Code (Deploy Pending) |
| **VULN-03** | Local SQLite cache not cleared on logout (shared-device data exposure) | **HIGH** | `lib/features/auth/presentation/providers/auth_provider.dart` (L72–L77), `app_local_database_*.dart` | Fixed in Code |
| **VULN-04** | Default seed passwords & `login_pass.md` committed in Git history | **HIGH** | `login_pass.md` (git commit `3c8b201`), `004_seed.sql`, `008_school_staff.sql` | Mitigated (`login_pass.md` deleted & ignored); **Rotation Required** |
| **VULN-05** | `create-teacher` allows arbitrary `role` assignment (including `'admin'`) & lacks input validation | **HIGH** | `supabase/functions/create-teacher/index.ts` (L88–L107) | Fixed in Code (Deploy Pending) |
| **VULN-06** | `ai_content` UPDATE policy allows teachers to self-share content (`is_shared = true`) | **MEDIUM** | `supabase/migrations/006_ai_teaching_tools.sql` (L116–L125) | Fixed in SQL & `009_security_hardening.sql` (Deploy Pending) |
| **VULN-07** | `notifications` UPDATE policy allows users to alter `message`/`type`/`metadata` | **MEDIUM** | `supabase/migrations/003_rls.sql` (L216–L220) | Fixed via trigger in `009_security_hardening.sql` (Deploy Pending) |
| **VULN-08** | `restart_database.sql` omits `date = school_today()` in teacher attendance RLS | **MEDIUM** | `supabase/restart_database.sql` (L360–L378) | Fixed in SQL & `009_security_hardening.sql` (Deploy Pending) |
| **VULN-09** | CSV Formula Injection (CWE-1236) in attendance report exports | **MEDIUM** | `lib/features/reports/data/services/csv_export_service.dart` (L41–L55) | Fixed in Code |
| **VULN-10** | Wildcard CORS (`*`) & raw `err.message` returned in HTTP 500 Edge Function responses | **LOW** | `supabase/functions/*/index.ts` | Fixed (`ALLOWED_ORIGIN` env support + generic 500 error) |
| **VULN-11** | `AndroidManifest.xml` missing `android:allowBackup="false"` | **LOW** | `android/app/src/main/AndroidManifest.xml` (L2–L5) | Fixed in Config |
| **VULN-12** | Hardcoded Supabase URL & publishable key previously in `supabase_config.dart` | **INFO** | `lib/core/supabase/supabase_config.dart` | Removed; runtime `ApiKeySetupScreen` added; backup in gitignored `test_api_key.local.txt` |

---

## 4. Domain-by-Domain Security Analysis

### Admin Panel & Authorization
- Frontend route guards in `lib/app/router.dart` isolate `/admin` and `/teacher` strictly by `profile.isAdmin` / `profile.isTeacher`.
- Backend RLS policies enforce `is_admin()` (`SECURITY DEFINER`) on `profiles`, `classes`, `students`, `holidays`, `settings`, `substitute_assignments`, `teacher_attendance`, `ai_teaching_quotas`, and full `ai_content`/`attendance` management.
- **Confirmed gap fixed:** `handle_new_user()` and `create-teacher` previously trusted caller-supplied roles; both are now hardened.

### Authentication & Session Management
- Authentication uses Supabase Auth (`signInWithPassword`) with bcrypt password hashing managed server-side.
- `router.dart` no longer unmounts `LoginScreen` during sign-in loading, ensuring errors are properly displayed.
- `AuthNotifier.logout()` now clears local SQLite/in-memory student & attendance caches before calling `signOut()`.

### Database & Supabase RLS
- RLS is enabled on all core tables (`003_rls.sql`), AI tables (`006_ai_teaching_tools.sql`), and `teacher_attendance`.
- No `service_role` key is present anywhere in client-side `lib/` code.
- `009_security_hardening.sql` provides a single non-destructive script to deploy the hardened trigger and RLS fixes.

### Student Data Privacy & Offline Sync
- `AttendanceRepository.getTeacherAssignedClasses()` explicitly filters both online responses and offline SQLite fallback records by the logged-in user ID.
- `teacherClassesProvider`, `schoolClosureProvider`, `classSessionStatusProvider`, and `teacherActiveSubstitutesProvider` all watch `authNotifierProvider` to prevent stale cross-user state.
- `clearUserCache()` removes cached student/class/attendance rows on logout.
- `android:allowBackup="false"` prevents Android Auto Backup from copying the local SQLite database.

### File Handling (CSV & PDF)
- CSV report exports now sanitize formula-triggering cells (`=`, `+`, `-`, `@`, `\t`, `\r`) via `_sanitizeCell()`.
- PDF exports for worksheets and quizzes run completely offline via `pdf`/`printing` and default Teacher Answer Keys to **off**.

---

## 5. Remaining Risks & Recommendations

1. **Deploy SQL & Edge Functions:** Run `supabase/migrations/009_security_hardening.sql` and redeploy `create-teacher`, `missing-attendance-check`, and `generate-content`.
2. **Disable Public Sign-Up:** Turn off public email sign-up in Supabase Dashboard → Authentication → Providers → Email.
3. **Rotate Default Passwords:** Replace default seed passwords on all live school accounts.
4. **Configure `CRON_SECRET` & `ALLOWED_ORIGIN`:** Set both secrets in Supabase Edge Function secrets for `missing-attendance-check` and web CORS restriction.
5. **Re-run Live Verification:** Execute the manual runtime tests listed in `SECURITY_TEST_RESULTS.md` using dedicated staging/test accounts.
