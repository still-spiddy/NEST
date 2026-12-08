-- ============================================================================
-- NEST Hostel Management System - Complete PostgreSQL / Supabase Schema
-- Covers all 8 modules + existing script/auth.js public.profiles integration
-- ============================================================================

-- 1. Helper trigger function to auto-maintain updated_at
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- 2. PROFILES (Users & 5 Roles - matches script/auth.js)
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL UNIQUE CHECK (email ~* '^[^@\s]+@iiitl\.ac\.in$'),
  full_name TEXT NOT NULL,
  role TEXT NOT NULL DEFAULT 'Student'
    CHECK (role IN ('Student', 'Warden', 'Admin', 'Security', 'MessComitee', 'MessCommittee')),
  roll_number TEXT UNIQUE,
  department TEXT,
  year_of_study SMALLINT CHECK (year_of_study BETWEEN 1 AND 6),
  gender TEXT CHECK (gender IN ('Male', 'Female', 'Other')),
  phone TEXT,
  emergency_contact_name TEXT,
  emergency_contact_phone TEXT,
  assigned_block TEXT,
  staff_specialization TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Automatically create a profiles row when a user is created in Supabase Auth
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role TEXT;
  v_name TEXT;
BEGIN
  v_role := COALESCE(NEW.raw_user_meta_data->>'role', 'Student');
  IF v_role NOT IN ('Student', 'Warden', 'Admin', 'Security', 'MessComitee', 'MessCommittee') THEN
    v_role := 'Student';
  END IF;

  v_name := COALESCE(
    NULLIF(TRIM(NEW.raw_user_meta_data->>'full_name'), ''),
    split_part(NEW.email, '@', 1)
  );

  INSERT INTO public.profiles (id, email, full_name, role, assigned_block, roll_number)
  VALUES (
    NEW.id,
    LOWER(NEW.email),
    v_name,
    v_role,
    NEW.raw_user_meta_data->>'assigned_block',
    NULLIF(TRIM(NEW.raw_user_meta_data->>'roll_number'), '')
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 3. ROOMS & ROOM ALLOTMENT
CREATE TABLE IF NOT EXISTS public.rooms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_code TEXT NOT NULL UNIQUE,
  hostel_name TEXT NOT NULL,
  block TEXT NOT NULL,
  floor SMALLINT NOT NULL CHECK (floor >= 0),
  capacity SMALLINT NOT NULL DEFAULT 2 CHECK (capacity BETWEEN 1 AND 6),
  room_type TEXT NOT NULL DEFAULT 'double'
    CHECK (room_type IN ('single', 'double', 'triple', 'dorm')),
  status TEXT NOT NULL DEFAULT 'vacant'
    CHECK (status IN ('vacant', 'partial', 'allotted', 'override', 'maintenance')),
  is_locked BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_rooms_updated_at ON public.rooms;
CREATE TRIGGER trg_rooms_updated_at
  BEFORE UPDATE ON public.rooms
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.allotment_cycles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  semester TEXT NOT NULL UNIQUE,
  hostel_name TEXT NOT NULL DEFAULT 'All hostels',
  status TEXT NOT NULL DEFAULT 'draft'
    CHECK (status IN ('draft', 'locked', 'archived')),
  rules JSONB NOT NULL DEFAULT '{
    "same_year_priority": true,
    "mutual_roommate_bonus": 30,
    "quiet_hours_weight": 20,
    "department_mix": false
  }'::jsonb,
  locked_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  locked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_allotment_cycles_updated_at ON public.allotment_cycles;
CREATE TRIGGER trg_allotment_cycles_updated_at
  BEFORE UPDATE ON public.allotment_cycles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.room_preferences (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  cycle_id UUID NOT NULL REFERENCES public.allotment_cycles(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  preferred_block TEXT,
  preferred_floor SMALLINT,
  preferred_roommate_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  sleep_schedule TEXT CHECK (sleep_schedule IN ('early_bird', 'night_owl', 'flexible')),
  study_preference TEXT CHECK (study_preference IN ('quiet', 'moderate', 'collaborative')),
  notes TEXT,
  submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (cycle_id, student_id)
);

DROP TRIGGER IF EXISTS trg_room_preferences_updated_at ON public.room_preferences;
CREATE TRIGGER trg_room_preferences_updated_at
  BEFORE UPDATE ON public.room_preferences
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.room_allotments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  cycle_id UUID NOT NULL REFERENCES public.allotment_cycles(id) ON DELETE CASCADE,
  room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  bed_number SMALLINT NOT NULL CHECK (bed_number >= 1),
  allotment_type TEXT NOT NULL DEFAULT 'algorithm'
    CHECK (allotment_type IN ('algorithm', 'override', 'manual')),
  status TEXT NOT NULL DEFAULT 'draft'
    CHECK (status IN ('draft', 'locked', 'vacated')),
  override_reason TEXT,
  allotment_reason TEXT,
  score_breakdown JSONB NOT NULL DEFAULT '{}'::jsonb,
  allotted_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_active_student_per_cycle
  ON public.room_allotments (cycle_id, student_id)
  WHERE status <> 'vacated';

CREATE UNIQUE INDEX IF NOT EXISTS uq_active_bed_per_cycle
  ON public.room_allotments (cycle_id, room_id, bed_number)
  WHERE status <> 'vacated';

DROP TRIGGER IF EXISTS trg_room_allotments_updated_at ON public.room_allotments;
CREATE TRIGGER trg_room_allotments_updated_at
  BEFORE UPDATE ON public.room_allotments
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 4. COMPLAINTS & TIMELINE UPDATES
CREATE TABLE IF NOT EXISTS public.complaints (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_code TEXT NOT NULL UNIQUE
    DEFAULT ('CMP-' || UPPER(SUBSTRING(gen_random_uuid()::TEXT, 1, 6))),
  student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  block TEXT NOT NULL,
  location TEXT NOT NULL,
  category TEXT NOT NULL
    CHECK (category IN ('Wi-Fi', 'Electrical', 'Plumbing', 'Furniture', 'Cleaning', 'Other')),
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  photo_url TEXT,
  status TEXT NOT NULL DEFAULT 'open'
    CHECK (status IN ('open', 'in_progress', 'resolved')),
  assigned_to_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  assigned_team_label TEXT,
  resolution_summary TEXT,
  rating SMALLINT CHECK (rating BETWEEN 1 AND 5),
  rating_comment TEXT,
  resolved_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_complaints_updated_at ON public.complaints;
CREATE TRIGGER trg_complaints_updated_at
  BEFORE UPDATE ON public.complaints
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.complaint_updates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  complaint_id UUID NOT NULL REFERENCES public.complaints(id) ON DELETE CASCADE,
  author_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  author_label TEXT NOT NULL,
  message TEXT NOT NULL,
  status_snapshot TEXT CHECK (status_snapshot IN ('open', 'in_progress', 'resolved')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. LEAVE & QR OUTPASSES
CREATE SEQUENCE IF NOT EXISTS public.leave_code_seq START 2842;

CREATE TABLE IF NOT EXISTS public.leaves (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  leave_code TEXT NOT NULL UNIQUE
    DEFAULT ('NEST-LV-' || nextval('public.leave_code_seq')::TEXT),
  student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  block TEXT NOT NULL,
  leave_type TEXT NOT NULL DEFAULT 'Home visit',
  reason TEXT NOT NULL,
  destination TEXT NOT NULL,
  emergency_contact_name TEXT NOT NULL,
  emergency_contact_phone TEXT NOT NULL,
  from_date DATE NOT NULL,
  to_date DATE NOT NULL,
  expected_return_at TIMESTAMPTZ NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'approved', 'rejected', 'checked_out', 'returned', 'cancelled')),
  reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  rejection_reason TEXT,
  qr_token UUID UNIQUE,
  gate_out_at TIMESTAMPTZ,
  gate_out_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  gate_in_at TIMESTAMPTZ,
  gate_in_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (to_date >= from_date)
);

CREATE OR REPLACE FUNCTION public.handle_leave_approval()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.status = 'approved' AND OLD.status IS DISTINCT FROM 'approved' THEN
    NEW.qr_token := COALESCE(NEW.qr_token, gen_random_uuid());
    NEW.reviewed_at := COALESCE(NEW.reviewed_at, NOW());
  ELSIF NEW.status = 'rejected' AND OLD.status IS DISTINCT FROM 'rejected' THEN
    NEW.reviewed_at := COALESCE(NEW.reviewed_at, NOW());
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_leaves_approval ON public.leaves;
CREATE TRIGGER trg_leaves_approval
  BEFORE UPDATE ON public.leaves
  FOR EACH ROW EXECUTE FUNCTION public.handle_leave_approval();

DROP TRIGGER IF EXISTS trg_leaves_updated_at ON public.leaves;
CREATE TRIGGER trg_leaves_updated_at
  BEFORE UPDATE ON public.leaves
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 6. VISITOR LOGS & SHIFT HANDOVERS
CREATE TABLE IF NOT EXISTS public.visitor_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  visitor_name TEXT NOT NULL,
  visiting_student_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  visiting_student_label TEXT NOT NULL,
  relation TEXT NOT NULL
    CHECK (relation IN ('Parent / guardian', 'Mother', 'Father', 'Sibling', 'Friend', 'Guardian', 'Other')),
  phone TEXT NOT NULL,
  photo_id_verified BOOLEAN NOT NULL DEFAULT TRUE,
  entry_time TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expected_exit_time TIMESTAMPTZ,
  exit_time TIMESTAMPTZ,
  status TEXT GENERATED ALWAYS AS (
    CASE WHEN exit_time IS NULL THEN 'inside' ELSE 'exited' END
  ) STORED,
  logged_in_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  logged_out_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  shift_name TEXT NOT NULL DEFAULT 'Evening'
    CHECK (shift_name IN ('Morning', 'Afternoon', 'Evening', 'Night')),
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_visitor_logs_updated_at ON public.visitor_logs;
CREATE TRIGGER trg_visitor_logs_updated_at
  BEFORE UPDATE ON public.visitor_logs
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.gate_handovers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  shift_date DATE NOT NULL DEFAULT CURRENT_DATE,
  shift_name TEXT NOT NULL CHECK (shift_name IN ('Morning', 'Afternoon', 'Evening', 'Night')),
  outgoing_guard_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  incoming_guard_name TEXT,
  visitors_inside_count INT NOT NULL DEFAULT 0,
  total_entries_count INT NOT NULL DEFAULT 0,
  summary_notes TEXT,
  handed_over_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. MESS MENUS, FEEDBACK & REBATES
CREATE TABLE IF NOT EXISTS public.mess_menus (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  menu_date DATE NOT NULL,
  meal_type TEXT NOT NULL CHECK (meal_type IN ('Breakfast', 'Lunch', 'Snacks', 'Dinner')),
  items TEXT NOT NULL,
  serving_time TEXT,
  published_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (menu_date, meal_type)
);

DROP TRIGGER IF EXISTS trg_mess_menus_updated_at ON public.mess_menus;
CREATE TRIGGER trg_mess_menus_updated_at
  BEFORE UPDATE ON public.mess_menus
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.mess_feedback (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  menu_id UUID NOT NULL REFERENCES public.mess_menus(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (menu_id, student_id)
);

CREATE TABLE IF NOT EXISTS public.mess_rebates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  leave_id UUID REFERENCES public.leaves(id) ON DELETE SET NULL,
  from_date DATE NOT NULL,
  to_date DATE NOT NULL,
  days_count INT GENERATED ALWAYS AS ((to_date - from_date) + 1) STORED,
  reason TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'approved', 'rejected')),
  rebate_amount NUMERIC(10, 2) NOT NULL DEFAULT 0,
  reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (to_date >= from_date)
);

DROP TRIGGER IF EXISTS trg_mess_rebates_updated_at ON public.mess_rebates;
CREATE TRIGGER trg_mess_rebates_updated_at
  BEFORE UPDATE ON public.mess_rebates
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 8. FEES & RECEIPTS
CREATE TABLE IF NOT EXISTS public.fee_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  fee_type TEXT NOT NULL CHECK (fee_type IN ('hostel_fee', 'mess_fee', 'fine', 'other')),
  title TEXT NOT NULL,
  period_label TEXT NOT NULL,
  amount NUMERIC(10, 2) NOT NULL CHECK (amount >= 0),
  due_date DATE NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'paid', 'overdue', 'waived')),
  receipt_number TEXT UNIQUE,
  payment_method TEXT,
  transaction_ref TEXT,
  paid_at TIMESTAMPTZ,
  verified_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_fee_records_updated_at ON public.fee_records;
CREATE TRIGGER trg_fee_records_updated_at
  BEFORE UPDATE ON public.fee_records
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 9. NOTICES
CREATE TABLE IF NOT EXISTS public.notices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  target_scope TEXT NOT NULL DEFAULT 'all_hostels',
  category TEXT NOT NULL DEFAULT 'general'
    CHECK (category IN ('general', 'fees', 'maintenance', 'mess', 'urgent')),
  is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
  author_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  author_label TEXT NOT NULL,
  published_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expires_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_notices_updated_at ON public.notices;
CREATE TRIGGER trg_notices_updated_at
  BEFORE UPDATE ON public.notices
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 10. INDEXES FOR FAST QUERIES
CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles(role);
CREATE INDEX IF NOT EXISTS idx_rooms_block_floor ON public.rooms(block, floor);
CREATE INDEX IF NOT EXISTS idx_room_allotments_room ON public.room_allotments(room_id);
CREATE INDEX IF NOT EXISTS idx_room_allotments_student ON public.room_allotments(student_id);
CREATE INDEX IF NOT EXISTS idx_complaints_student_status ON public.complaints(student_id, status);
CREATE INDEX IF NOT EXISTS idx_complaints_block_status ON public.complaints(block, status);
CREATE INDEX IF NOT EXISTS idx_leaves_student_status ON public.leaves(student_id, status);
CREATE INDEX IF NOT EXISTS idx_leaves_block_status ON public.leaves(block, status);
CREATE INDEX IF NOT EXISTS idx_visitor_logs_status_entry ON public.visitor_logs(status, entry_time DESC);
CREATE INDEX IF NOT EXISTS idx_mess_menus_date ON public.mess_menus(menu_date);
CREATE INDEX IF NOT EXISTS idx_fee_records_student_status ON public.fee_records(student_id, status);
CREATE INDEX IF NOT EXISTS idx_notices_scope_pinned ON public.notices(target_scope, is_pinned, published_at DESC);

-- 11. REPORTING VIEWS & QR GATE VERIFICATION RPC
CREATE OR REPLACE VIEW public.v_block_occupancy
WITH (security_invoker = true) AS
SELECT
  r.block,
  COUNT(DISTINCT r.id) AS total_rooms,
  SUM(r.capacity) AS total_beds,
  COUNT(ra.id) FILTER (WHERE ra.status <> 'vacated') AS occupied_beds,
  GREATEST(SUM(r.capacity) - COUNT(ra.id) FILTER (WHERE ra.status <> 'vacated'), 0) AS vacant_beds,
  ROUND(
    (COUNT(ra.id) FILTER (WHERE ra.status <> 'vacated')::NUMERIC / NULLIF(SUM(r.capacity), 0)) * 100,
    1
  ) AS occupancy_pct
FROM public.rooms r
LEFT JOIN public.room_allotments ra ON ra.room_id = r.id AND ra.status <> 'vacated'
GROUP BY r.block;

CREATE OR REPLACE VIEW public.v_complaint_category_summary
WITH (security_invoker = true) AS
SELECT
  block,
  category,
  COUNT(*) FILTER (WHERE status IN ('open', 'in_progress')) AS active_count,
  COUNT(*) FILTER (WHERE status = 'open' AND assigned_to_id IS NULL AND assigned_team_label IS NULL) AS unassigned_count
FROM public.complaints
GROUP BY block, category;

CREATE OR REPLACE VIEW public.v_active_visitors
WITH (security_invoker = true) AS
SELECT
  id,
  visitor_name,
  visiting_student_label,
  relation,
  phone,
  entry_time,
  shift_name
FROM public.visitor_logs
WHERE exit_time IS NULL
ORDER BY entry_time DESC;

-- Gate QR scan RPC for Security / Admin
CREATE OR REPLACE FUNCTION public.verify_and_scan_outpass(
  p_qr_token UUID,
  p_action TEXT -- 'check_out' or 'check_in'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_caller_role TEXT;
  v_leave public.leaves%ROWTYPE;
  v_student_name TEXT;
BEGIN
  SELECT role INTO v_caller_role
  FROM public.profiles
  WHERE id = auth.uid();

  IF v_caller_role IS NULL OR v_caller_role NOT IN ('Security', 'Admin') THEN
    RAISE EXCEPTION 'Only Security or Admin can scan gate outpasses.';
  END IF;

  SELECT * INTO v_leave
  FROM public.leaves
  WHERE qr_token = p_qr_token;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'message', 'Invalid or unknown QR outpass.');
  END IF;

  SELECT full_name INTO v_student_name
  FROM public.profiles
  WHERE id = v_leave.student_id;

  IF p_action = 'check_out' THEN
    IF v_leave.status <> 'approved' THEN
      RETURN jsonb_build_object(
        'ok', false,
        'message', 'Outpass is not in approved state (current: ' || v_leave.status || ').'
      );
    END IF;

    UPDATE public.leaves
    SET status = 'checked_out',
        gate_out_at = NOW(),
        gate_out_by = auth.uid()
    WHERE id = v_leave.id;

    RETURN jsonb_build_object(
      'ok', true,
      'action', 'checked_out',
      'leave_code', v_leave.leave_code,
      'student_name', v_student_name,
      'destination', v_leave.destination,
      'expected_return_at', v_leave.expected_return_at
    );

  ELSIF p_action = 'check_in' THEN
    IF v_leave.status <> 'checked_out' THEN
      RETURN jsonb_build_object(
        'ok', false,
        'message', 'Student has not checked out on this pass (current: ' || v_leave.status || ').'
      );
    END IF;

    UPDATE public.leaves
    SET status = 'returned',
        gate_in_at = NOW(),
        gate_in_by = auth.uid()
    WHERE id = v_leave.id;

    RETURN jsonb_build_object(
      'ok', true,
      'action', 'returned',
      'leave_code', v_leave.leave_code,
      'student_name', v_student_name
    );
  END IF;

  RAISE EXCEPTION 'Unsupported action: %', p_action;
END;
$$;

REVOKE ALL ON FUNCTION public.verify_and_scan_outpass(UUID, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.verify_and_scan_outpass(UUID, TEXT) FROM anon;
GRANT EXECUTE ON FUNCTION public.verify_and_scan_outpass(UUID, TEXT) TO authenticated;
