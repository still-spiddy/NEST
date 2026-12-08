-- ============================================================================
-- NEST Row Level Security (RLS) Policies & Storage Setup
-- ============================================================================

-- Non-recursive role/block helpers (prevents infinite recursion on profiles)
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

-- Prevent non-Admins from escalating their own role or assigned_block
CREATE OR REPLACE FUNCTION public.protect_profile_role_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND public.get_my_role() <> 'Admin' THEN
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
CREATE POLICY "profiles_select" ON public.profiles FOR SELECT TO authenticated
USING (
  id = auth.uid()
  OR public.get_my_role() IN ('Admin', 'Warden', 'Security', 'MessComitee')
  OR role IN ('Warden', 'Admin')
  OR EXISTS (
    SELECT 1
    FROM public.room_allotments me
    JOIN public.room_allotments mate
      ON me.room_id = mate.room_id
     AND me.cycle_id = mate.cycle_id
    WHERE me.student_id = auth.uid()
      AND mate.student_id = profiles.id
      AND me.status <> 'vacated'
      AND mate.status <> 'vacated'
  )
);

CREATE POLICY "profiles_update_self_or_admin" ON public.profiles FOR UPDATE TO authenticated
USING (id = auth.uid() OR public.get_my_role() = 'Admin')
WITH CHECK (id = auth.uid() OR public.get_my_role() = 'Admin');

-- ROOMS & ALLOTMENT CYCLES
CREATE POLICY "rooms_select_all" ON public.rooms FOR SELECT TO authenticated USING (true);
CREATE POLICY "rooms_admin_write" ON public.rooms FOR ALL TO authenticated
USING (public.get_my_role() = 'Admin')
WITH CHECK (public.get_my_role() = 'Admin');

CREATE POLICY "cycles_select_all" ON public.allotment_cycles FOR SELECT TO authenticated USING (true);
CREATE POLICY "cycles_admin_write" ON public.allotment_cycles FOR ALL TO authenticated
USING (public.get_my_role() = 'Admin')
WITH CHECK (public.get_my_role() = 'Admin');

-- ROOM PREFERENCES
CREATE POLICY "prefs_select" ON public.room_preferences FOR SELECT TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() IN ('Admin', 'Warden'));

CREATE POLICY "prefs_student_insert" ON public.room_preferences FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid());

CREATE POLICY "prefs_student_update" ON public.room_preferences FOR UPDATE TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() = 'Admin')
WITH CHECK (student_id = auth.uid() OR public.get_my_role() = 'Admin');

-- ROOM ALLOTMENTS
CREATE POLICY "allotments_select" ON public.room_allotments FOR SELECT TO authenticated
USING (
  student_id = auth.uid()
  OR public.get_my_role() IN ('Admin', 'Warden', 'Security')
  OR EXISTS (
    SELECT 1 FROM public.room_allotments me
    WHERE me.student_id = auth.uid()
      AND me.room_id = room_allotments.room_id
      AND me.cycle_id = room_allotments.cycle_id
      AND me.status <> 'vacated'
  )
);

CREATE POLICY "allotments_admin_write" ON public.room_allotments FOR ALL TO authenticated
USING (public.get_my_role() = 'Admin')
WITH CHECK (public.get_my_role() = 'Admin');

-- COMPLAINTS & UPDATES
CREATE POLICY "complaints_select" ON public.complaints FOR SELECT TO authenticated
USING (
  student_id = auth.uid()
  OR assigned_to_id = auth.uid()
  OR public.get_my_role() IN ('Warden', 'Admin')
);

CREATE POLICY "complaints_student_insert" ON public.complaints FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid());

CREATE POLICY "complaints_update" ON public.complaints FOR UPDATE TO authenticated
USING (
  public.get_my_role() IN ('Warden', 'Admin')
  OR (student_id = auth.uid() AND status = 'resolved')
)
WITH CHECK (
  public.get_my_role() IN ('Warden', 'Admin')
  OR (student_id = auth.uid() AND status = 'resolved')
);

CREATE POLICY "complaint_updates_select" ON public.complaint_updates FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.complaints c
    WHERE c.id = complaint_updates.complaint_id
      AND (c.student_id = auth.uid() OR public.get_my_role() IN ('Warden', 'Admin'))
  )
);

CREATE POLICY "complaint_updates_insert" ON public.complaint_updates FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.complaints c
    WHERE c.id = complaint_updates.complaint_id
      AND (c.student_id = auth.uid() OR public.get_my_role() IN ('Warden', 'Admin'))
  )
);

-- LEAVES & OUTPASSES
CREATE POLICY "leaves_select" ON public.leaves FOR SELECT TO authenticated
USING (
  student_id = auth.uid()
  OR public.get_my_role() IN ('Warden', 'Admin')
  OR (public.get_my_role() = 'Security' AND status IN ('approved', 'checked_out', 'returned'))
);

CREATE POLICY "leaves_student_insert" ON public.leaves FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid() AND status = 'pending');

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
CREATE POLICY "visitors_staff_all" ON public.visitor_logs FOR ALL TO authenticated
USING (public.get_my_role() IN ('Security', 'Warden', 'Admin'))
WITH CHECK (public.get_my_role() IN ('Security', 'Warden', 'Admin'));

CREATE POLICY "visitors_student_select_own" ON public.visitor_logs FOR SELECT TO authenticated
USING (visiting_student_id = auth.uid());

CREATE POLICY "handovers_staff_all" ON public.gate_handovers FOR ALL TO authenticated
USING (public.get_my_role() IN ('Security', 'Warden', 'Admin'))
WITH CHECK (public.get_my_role() IN ('Security', 'Warden', 'Admin'));

-- MESS MENUS, FEEDBACK, REBATES
CREATE POLICY "mess_menus_select_all" ON public.mess_menus FOR SELECT TO authenticated USING (true);
CREATE POLICY "mess_menus_committee_write" ON public.mess_menus FOR ALL TO authenticated
USING (public.get_my_role() IN ('MessComitee', 'Admin'))
WITH CHECK (public.get_my_role() IN ('MessComitee', 'Admin'));

CREATE POLICY "mess_feedback_select" ON public.mess_feedback FOR SELECT TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() IN ('MessComitee', 'Admin', 'Warden'));

CREATE POLICY "mess_feedback_student_write" ON public.mess_feedback FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid());

CREATE POLICY "mess_feedback_student_update" ON public.mess_feedback FOR UPDATE TO authenticated
USING (student_id = auth.uid())
WITH CHECK (student_id = auth.uid());

CREATE POLICY "mess_rebates_select" ON public.mess_rebates FOR SELECT TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() IN ('MessComitee', 'Admin', 'Warden'));

CREATE POLICY "mess_rebates_student_insert" ON public.mess_rebates FOR INSERT TO authenticated
WITH CHECK (student_id = auth.uid() AND status = 'pending');

CREATE POLICY "mess_rebates_committee_update" ON public.mess_rebates FOR UPDATE TO authenticated
USING (public.get_my_role() IN ('MessComitee', 'Admin'))
WITH CHECK (public.get_my_role() IN ('MessComitee', 'Admin'));

-- FEE RECORDS
CREATE POLICY "fees_select" ON public.fee_records FOR SELECT TO authenticated
USING (student_id = auth.uid() OR public.get_my_role() IN ('Admin', 'Warden'));

CREATE POLICY "fees_admin_write" ON public.fee_records FOR ALL TO authenticated
USING (public.get_my_role() = 'Admin')
WITH CHECK (public.get_my_role() = 'Admin');

-- NOTICES
CREATE POLICY "notices_select" ON public.notices FOR SELECT TO authenticated
USING (
  target_scope = 'all_hostels'
  OR target_scope = public.get_my_block()
  OR public.get_my_role() IN ('Admin', 'Warden')
);

CREATE POLICY "notices_staff_write" ON public.notices FOR ALL TO authenticated
USING (public.get_my_role() IN ('Warden', 'Admin', 'MessComitee'))
WITH CHECK (public.get_my_role() IN ('Warden', 'Admin', 'MessComitee'));

-- SUPABASE STORAGE: Complaint Photos Bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('complaint-photos', 'complaint-photos', false)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "complaint_photos_upload" ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'complaint-photos'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

CREATE POLICY "complaint_photos_read" ON storage.objects FOR SELECT TO authenticated
USING (
  bucket_id = 'complaint-photos'
  AND (
    (storage.foldername(name))[1] = auth.uid()::text
    OR public.get_my_role() IN ('Warden', 'Admin')
  )
);
