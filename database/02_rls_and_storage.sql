-- ============================================================================
-- NEST Row Level Security (RLS) Policies & Storage Setup (Idempotent)
-- ============================================================================

-- Grant schema, table, and sequence privileges to authenticated users (RLS enforces per-row access)
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- Allow both legacy 'MessComitee' and corrected 'MessCommittee' spellings
ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_role_check;

ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_role_check
  CHECK (role IN ('Student', 'Warden', 'Admin', 'Security', 'MessComitee', 'MessCommittee'));

-- Non-recursive role/block/roommate helpers (prevents RLS recursion)
CREATE OR REPLACE FUNCTION public.get_my_role()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role FROM public.profiles WHERE id = auth.uid();
$$;

CREATE OR REPLACE FUNCTION public.get_my_block()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT assigned_block FROM public.profiles WHERE id = auth.uid();
$$;

CREATE OR REPLACE FUNCTION public.is_same_room_as_me(p_room_id UUID, p_cycle_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.room_allotments
    WHERE student_id = auth.uid()
      AND room_id = p_room_id
      AND cycle_id = p_cycle_id
      AND status <> 'vacated'
  );
$$;

CREATE OR REPLACE FUNCTION public.is_my_roommate(p_other_student_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.room_allotments me
    JOIN public.room_allotments mate
      ON me.room_id = mate.room_id
     AND me.cycle_id = mate.cycle_id
    WHERE me.student_id = auth.uid()
      AND mate.student_id = p_other_student_id
      AND me.status <> 'vacated'
      AND mate.status <> 'vacated'
  );
$$;

-- Prevent non-Admins from escalating their own role or assigned_block
CREATE OR REPLACE FUNCTION public.protect_profile_role_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND COALESCE(public.get_my_role(), '') <> 'Admin' THEN
    IF NEW.role IS DISTINCT FROM OLD.role OR NEW.assigned_block IS DISTINCT FROM OLD.assigned_block THEN
      RAISE EXCEPTION 'Only an Admin can modify role or assigned_block.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_role ON public.profiles;
CREATE TRIGGER trg_protect_profile_role
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_role_fields();

-- Prevent students from modifying non-rating fields on resolved complaints
CREATE OR REPLACE FUNCTION public.protect_student_complaint_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND COALESCE(public.get_my_role(), '') NOT IN ('Warden', 'Admin') THEN
    IF NEW.student_id IS DISTINCT FROM OLD.student_id
       OR NEW.block IS DISTINCT FROM OLD.block
       OR NEW.location IS DISTINCT FROM OLD.location
       OR NEW.category IS DISTINCT FROM OLD.category
       OR NEW.title IS DISTINCT FROM OLD.title
       OR NEW.description IS DISTINCT FROM OLD.description
       OR NEW.photo_url IS DISTINCT FROM OLD.photo_url
       OR NEW.status IS DISTINCT FROM OLD.status
       OR NEW.assigned_to_id IS DISTINCT FROM OLD.assigned_to_id
       OR NEW.assigned_team_label IS DISTINCT FROM OLD.assigned_team_label
       OR NEW.resolution_summary IS DISTINCT FROM OLD.resolution_summary
       OR NEW.resolved_at IS DISTINCT FROM OLD.resolved_at THEN
      RAISE EXCEPTION 'Students can only update rating and rating_comment on resolved complaints.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_student_complaint ON public.complaints;
CREATE TRIGGER trg_protect_student_complaint
  BEFORE UPDATE ON public.complaints
  FOR EACH ROW EXECUTE FUNCTION public.protect_student_complaint_fields();

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.allotment_cycles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.room_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.room_allotments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.complaints ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.complaint_updates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.leaves ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.visitor_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.gate_handovers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.mess_menus ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.mess_feedback ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.mess_rebates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fee_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notices ENABLE ROW LEVEL SECURITY;

-- PROFILES
DROP POLICY IF EXISTS "profiles_select" ON public.profiles;
CREATE POLICY "profiles_select" ON public.profiles FOR SELECT TO authenticated
USING (
  id = auth.uid()
  OR public.get_my_role() IN ('Admin', 'Warden', 'Security', 'MessComitee', 'MessCommittee')
  OR role IN ('Warden', 'Admin')
  OR public.is_my_roommate(profiles.id)
);

DROP POLICY IF EXISTS "profiles_update_self_or_admin" ON public.profiles;
CREATE POLICY "profiles_update_self_or_admin" ON public.profiles FOR UPDATE TO authenticated
USING (id = auth.uid() OR public.get_my_role() = 'Admin')
WITH CHECK (id = auth.uid() OR public.get_my_role() = 'Admin');

-- ROOMS & ALLOTMENT CYCLES
DROP POLICY IF EXISTS "rooms_select_all" ON public.rooms;
CREATE POLICY "rooms_select_all" ON public.rooms FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "rooms_admin_write" ON public.rooms;
CREATE POLICY "rooms_admin_write" ON public.rooms FOR ALL TO authenticated
USING (public.get_my_role() = 'Admin')
WITH CHECK (public.get_my_role() = 'Admin');

DROP POLICY IF EXISTS "cycles_select_all" ON public.allotment_cycles;
CREATE POLICY "cycles_select_all" ON public.allotment_cycles FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "cycles_admin_write" ON public.allotment_cycles;
CREATE POLICY "cycles_admin_write" ON public.allotment_cycles FOR ALL TO authenticated
USING (public.get_my_role() = 'Admin')
WITH CHECK (public.get_my_role() = 'Admin');

-- ROOM PREFERENCES
DROP POLICY IF EXISTS "prefs_select" ON public.room_preferences;
CREATE POLICY "prefs_select" ON public.room_preferences FOR SELECT TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() IN ('Admin', 'Warden'));

DROP POLICY IF EXISTS "prefs_student_insert" ON public.room_preferences;
CREATE POLICY "prefs_student_insert" ON public.room_preferences FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid());

DROP POLICY IF EXISTS "prefs_student_update" ON public.room_preferences;
CREATE POLICY "prefs_student_update" ON public.room_preferences FOR UPDATE TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() = 'Admin')
WITH CHECK (student_id = auth.uid() OR public.get_my_role() = 'Admin');

-- ROOM ALLOTMENTS (non-recursive via SECURITY DEFINER helper)
DROP POLICY IF EXISTS "allotments_select" ON public.room_allotments;
CREATE POLICY "allotments_select" ON public.room_allotments FOR SELECT TO authenticated
USING (
  student_id = auth.uid()
  OR public.get_my_role() IN ('Admin', 'Warden', 'Security')
  OR public.is_same_room_as_me(room_allotments.room_id, room_allotments.cycle_id)
);

DROP POLICY IF EXISTS "allotments_admin_write" ON public.room_allotments;
CREATE POLICY "allotments_admin_write" ON public.room_allotments FOR ALL TO authenticated
USING (public.get_my_role() = 'Admin')
WITH CHECK (public.get_my_role() = 'Admin');

-- COMPLAINTS & UPDATES
DROP POLICY IF EXISTS "complaints_select" ON public.complaints;
CREATE POLICY "complaints_select" ON public.complaints FOR SELECT TO authenticated
USING (
  student_id = auth.uid()
  OR assigned_to_id = auth.uid()
  OR public.get_my_role() IN ('Warden', 'Admin')
);

DROP POLICY IF EXISTS "complaints_student_insert" ON public.complaints;
CREATE POLICY "complaints_student_insert" ON public.complaints FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid());

DROP POLICY IF EXISTS "complaints_update" ON public.complaints;
CREATE POLICY "complaints_update" ON public.complaints FOR UPDATE TO authenticated
USING (
  public.get_my_role() IN ('Warden', 'Admin')
  OR (student_id = auth.uid() AND status = 'resolved')
)
WITH CHECK (
  public.get_my_role() IN ('Warden', 'Admin')
  OR (student_id = auth.uid() AND status = 'resolved')
);

DROP POLICY IF EXISTS "complaint_updates_select" ON public.complaint_updates;
CREATE POLICY "complaint_updates_select" ON public.complaint_updates FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.complaints c
    WHERE c.id = complaint_updates.complaint_id
      AND (c.student_id = auth.uid() OR public.get_my_role() IN ('Warden', 'Admin'))
  )
);

DROP POLICY IF EXISTS "complaint_updates_insert" ON public.complaint_updates;
CREATE POLICY "complaint_updates_insert" ON public.complaint_updates FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.complaints c
    WHERE c.id = complaint_updates.complaint_id
      AND (c.student_id = auth.uid() OR public.get_my_role() IN ('Warden', 'Admin'))
  )
);

-- LEAVES & OUTPASSES
DROP POLICY IF EXISTS "leaves_select" ON public.leaves;
CREATE POLICY "leaves_select" ON public.leaves FOR SELECT TO authenticated
USING (
  student_id = auth.uid()
  OR public.get_my_role() IN ('Warden', 'Admin')
  OR (public.get_my_role() = 'Security' AND status IN ('approved', 'checked_out', 'returned'))
);

DROP POLICY IF EXISTS "leaves_student_insert" ON public.leaves;
CREATE POLICY "leaves_student_insert" ON public.leaves FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid() AND status = 'pending');

DROP POLICY IF EXISTS "leaves_update" ON public.leaves;
CREATE POLICY "leaves_update" ON public.leaves FOR UPDATE TO authenticated
USING (
  public.get_my_role() IN ('Warden', 'Admin')
  OR (student_id = auth.uid() AND status = 'pending')
)
WITH CHECK (
  public.get_my_role() IN ('Warden', 'Admin')
  OR (student_id = auth.uid() AND status = 'cancelled')
);

-- VISITOR LOGS & HANDOVERS
DROP POLICY IF EXISTS "visitors_staff_all" ON public.visitor_logs;
CREATE POLICY "visitors_staff_all" ON public.visitor_logs FOR ALL TO authenticated
USING (public.get_my_role() IN ('Security', 'Warden', 'Admin'))
WITH CHECK (public.get_my_role() IN ('Security', 'Warden', 'Admin'));

DROP POLICY IF EXISTS "visitors_student_select_own" ON public.visitor_logs;
CREATE POLICY "visitors_student_select_own" ON public.visitor_logs FOR SELECT TO authenticated
USING (visiting_student_id = auth.uid());

DROP POLICY IF EXISTS "handovers_staff_all" ON public.gate_handovers;
CREATE POLICY "handovers_staff_all" ON public.gate_handovers FOR ALL TO authenticated
USING (public.get_my_role() IN ('Security', 'Warden', 'Admin'))
WITH CHECK (public.get_my_role() IN ('Security', 'Warden', 'Admin'));

-- MESS MENUS, FEEDBACK, REBATES
DROP POLICY IF EXISTS "mess_menus_select_all" ON public.mess_menus;
CREATE POLICY "mess_menus_select_all" ON public.mess_menus FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "mess_menus_committee_write" ON public.mess_menus;
CREATE POLICY "mess_menus_committee_write" ON public.mess_menus FOR ALL TO authenticated
USING (public.get_my_role() IN ('MessComitee', 'MessCommittee', 'Admin'))
WITH CHECK (public.get_my_role() IN ('MessComitee', 'MessCommittee', 'Admin'));

DROP POLICY IF EXISTS "mess_feedback_select" ON public.mess_feedback;
CREATE POLICY "mess_feedback_select" ON public.mess_feedback FOR SELECT TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() IN ('MessComitee', 'MessCommittee', 'Admin', 'Warden'));

DROP POLICY IF EXISTS "mess_feedback_student_write" ON public.mess_feedback;
CREATE POLICY "mess_feedback_student_write" ON public.mess_feedback FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid());

DROP POLICY IF EXISTS "mess_feedback_student_update" ON public.mess_feedback;
CREATE POLICY "mess_feedback_student_update" ON public.mess_feedback FOR UPDATE TO authenticated
USING (student_id = auth.uid())
WITH CHECK (student_id = auth.uid());

DROP POLICY IF EXISTS "mess_rebates_select" ON public.mess_rebates;
CREATE POLICY "mess_rebates_select" ON public.mess_rebates FOR SELECT TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() IN ('MessComitee', 'MessCommittee', 'Admin', 'Warden'));

DROP POLICY IF EXISTS "mess_rebates_student_insert" ON public.mess_rebates;
CREATE POLICY "mess_rebates_student_insert" ON public.mess_rebates FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid() AND status = 'pending');

DROP POLICY IF EXISTS "mess_rebates_committee_update" ON public.mess_rebates;
CREATE POLICY "mess_rebates_committee_update" ON public.mess_rebates FOR UPDATE TO authenticated
USING (public.get_my_role() IN ('MessComitee', 'MessCommittee', 'Admin'))
WITH CHECK (public.get_my_role() IN ('MessComitee', 'MessCommittee', 'Admin'));

-- FEE RECORDS
DROP POLICY IF EXISTS "fees_select" ON public.fee_records;
CREATE POLICY "fees_select" ON public.fee_records FOR SELECT TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() IN ('Admin', 'Warden'));

DROP POLICY IF EXISTS "fees_admin_write" ON public.fee_records;
CREATE POLICY "fees_admin_write" ON public.fee_records FOR ALL TO authenticated
USING (public.get_my_role() = 'Admin')
WITH CHECK (public.get_my_role() = 'Admin');

-- NOTICES
DROP POLICY IF EXISTS "notices_select" ON public.notices;
CREATE POLICY "notices_select" ON public.notices FOR SELECT TO authenticated
USING (
  target_scope = 'all_hostels'
  OR target_scope = public.get_my_block()
  OR public.get_my_role() IN ('Admin', 'Warden')
);

DROP POLICY IF EXISTS "notices_staff_write" ON public.notices;
CREATE POLICY "notices_staff_write" ON public.notices FOR ALL TO authenticated
USING (public.get_my_role() IN ('Warden', 'Admin', 'MessComitee', 'MessCommittee'))
WITH CHECK (public.get_my_role() IN ('Warden', 'Admin', 'MessComitee', 'MessCommittee'));

-- SUPABASE STORAGE: Complaint Photos Bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('complaint-photos', 'complaint-photos', false)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "complaint_photos_upload" ON storage.objects;
CREATE POLICY "complaint_photos_upload" ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'complaint-photos'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS "complaint_photos_read" ON storage.objects;
CREATE POLICY "complaint_photos_read" ON storage.objects FOR SELECT TO authenticated
USING (
  bucket_id = 'complaint-photos'
  AND (
    (storage.foldername(name))[1] = auth.uid()::text
    OR public.get_my_role() IN ('Warden', 'Admin')
  )
);

-- Restrict QR outpass scan RPC execution strictly to authenticated users
REVOKE ALL ON FUNCTION public.verify_and_scan_outpass(UUID, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.verify_and_scan_outpass(UUID, TEXT) FROM anon;
GRANT EXECUTE ON FUNCTION public.verify_and_scan_outpass(UUID, TEXT) TO authenticated;
