-- ============================================================
-- Migration 009: Security Hardening (Non-Destructive)
-- Run this in your Supabase SQL Editor to apply all RLS and
-- trigger security fixes discovered during the audit.
-- ============================================================

-- 1. Prevent privilege escalation via raw_user_meta_data->>'role'
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO profiles (id, email, name, role)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data ->> 'name', split_part(NEW.email, '@', 1)),
    'teacher'
  );
  RETURN NEW;
END;
$$;

-- 2. Enforce today-only attendance writes for teachers
DROP POLICY IF EXISTS "teacher_insert_attendance" ON attendance;
CREATE POLICY "teacher_insert_attendance"
  ON attendance FOR INSERT
  WITH CHECK (
    is_active_user()
    AND teacher_has_class_access(class_id, date)
    AND date = school_today()
    AND marked_by = auth.uid()
  );

DROP POLICY IF EXISTS "teacher_update_attendance" ON attendance;
CREATE POLICY "teacher_update_attendance"
  ON attendance FOR UPDATE
  USING (
    is_active_user()
    AND teacher_has_class_access(class_id, date)
    AND date = school_today()
  )
  WITH CHECK (
    is_active_user()
    AND teacher_has_class_access(class_id, date)
    AND date = school_today()
    AND marked_by = auth.uid()
  );

-- 3. Prevent teachers from self-sharing AI content globally
DROP POLICY IF EXISTS "teacher_update_ai_content" ON ai_content;
CREATE POLICY "teacher_update_ai_content"
  ON ai_content FOR UPDATE
  USING (
    is_active_user()
    AND created_by = auth.uid()
  )
  WITH CHECK (
    is_active_user()
    AND created_by = auth.uid()
    AND is_shared = false
  );

-- 4. Restrict non-admin notification updates strictly to is_read
CREATE OR REPLACE FUNCTION enforce_notification_update_scope()
RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT is_admin() THEN
    IF NEW.user_id IS DISTINCT FROM OLD.user_id
       OR NEW.type IS DISTINCT FROM OLD.type
       OR NEW.message IS DISTINCT FROM OLD.message
       OR NEW.metadata IS DISTINCT FROM OLD.metadata
       OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
      RAISE EXCEPTION 'Only is_read can be updated by non-admin users.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_notification_update_scope ON notifications;
CREATE TRIGGER trg_enforce_notification_update_scope
  BEFORE UPDATE ON notifications
  FOR EACH ROW
  EXECUTE FUNCTION enforce_notification_update_scope();
