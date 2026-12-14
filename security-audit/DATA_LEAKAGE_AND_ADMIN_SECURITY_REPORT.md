# Data Leakage & Admin Security Report

> **Important:** Per security policy, no actual passwords, API keys, tokens, or private credentials are printed in this report.

---

## 1. Sensitive Information Exposure Findings

### Exposure 1: Default Seed Credentials in Git History & SQL Migrations (HIGH)
- **What was exposed:** A shared default password for seeded admin, teacher, and support staff accounts.
- **Locations:**
  - `login_pass.md` (committed in Git commit `3c8b201`, deleted in `5060059`, added to `.gitignore`).
  - `supabase/migrations/004_seed.sql` (seed user creation statements).
  - `supabase/migrations/008_school_staff.sql` (staff creation statements).
- **Publicly accessible:** Yes, if pushed to a public GitHub repository.
- **Impact:** Anyone with repository read access could sign into seeded accounts (including Admin) if default passwords remain active.
- **Corrective Action:** Removed `login_pass.md` from HEAD and added it to `.gitignore`.
- **Credential Rotation Required:** **YES** — change the Admin password and all teacher/staff passwords in the live Supabase project, and purge `login_pass.md` from Git history if the repository is public (`git filter-repo` or BFG Repo-Cleaner).

### Exposure 2: Hardcoded Supabase URL & Publishable Key (INFO)
- **What was exposed:** Supabase project URL and public/publishable client key.
- **Location:** `lib/core/supabase/supabase_config.dart` (previously lines 14–16).
- **Publicly accessible:** Yes (expected for client publishable keys; RLS protects data).
- **Corrective Action:** Removed from source code; app now prompts at runtime via `ApiKeySetupScreen`. Local testing copy stored in gitignored `test_api_key.local.txt`.
- **Rotation Required:** Optional (only if you want to isolate your test project).

### Exposure 3: Service-Role Key & AI Provider Keys
- **Check performed:** Full scan across `lib/` and client config.
- **Result:** **None found** in client-side code. `SUPABASE_SERVICE_ROLE_KEY`, `GROQ_API_KEY`, `GEMINI_API_KEY`, and `OPENROUTER_API_KEY` are only read server-side inside Supabase Edge Functions via `Deno.env.get(...)`.

---

## 2. Admin Panel & Authorization Findings

1. **Admin Dashboard Access (`ADM-01`–`ADM-03`):** Properly guarded in `lib/app/router.dart` (`profile.isAdmin`) and backed by `is_admin()` RLS on all tables.
2. **Admin API Access (`ADM-04`):** `create-teacher` verifies JWT + active `admin` role in `profiles`. Previously allowed setting `role = 'admin'` via payload; **fixed** to reject `'admin'` with `403`.
3. **Role Manipulation (`ADM-05`):** Previously, `handle_new_user()` copied `raw_user_meta_data->>'role'` directly into `profiles.role`. **Fixed** to always default new accounts to `'teacher'`.
4. **Unauthenticated Scheduled Endpoint (`DB-11`):** `missing-attendance-check` previously ran `service_role` queries with no authentication. **Fixed** to require `CRON_SECRET`, `service_role` token, or active Admin JWT.
5. **Notification Integrity:** Added `trg_enforce_notification_update_scope` in `009_security_hardening.sql` so non-admins can only update `is_read`.

---

## 3. Final Verification Status
- **Static checks passed:** No hardcoded secrets in `lib/`, auth guards verified, cache wipe on logout added, CSV injection neutralized, Android backup disabled.
- **Pending live verification:** Executing `009_security_hardening.sql`, redeploying the 3 Edge Functions, disabling public email sign-up, and rotating default passwords in the Supabase Dashboard.
