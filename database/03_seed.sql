-- ============================================================================
-- NEST Sample Seed Data (matches the 7 UI prototypes)
-- Safe to re-run; user-linked rows populate automatically once Auth users exist
-- ============================================================================

-- Optional: After creating users in Supabase Auth -> Users, update their roles:
-- UPDATE public.profiles SET full_name = 'Aarav Sharma', role = 'Student', assigned_block = 'Block B', department = 'CSE', year_of_study = 2, emergency_contact_name = 'Rakesh Sharma', emergency_contact_phone = '+91 80080 80080' WHERE email = 'aarav.sharma@iiitl.ac.in';
-- UPDATE public.profiles SET full_name = 'Rohan Verma', role = 'Student', assigned_block = 'Block B', department = 'CSE', year_of_study = 2 WHERE email = 'rohan.verma@iiitl.ac.in';
-- UPDATE public.profiles SET full_name = 'Dr. Anil Singh', role = 'Warden', assigned_block = 'Block B' WHERE email = 'anil.singh@iiitl.ac.in';
-- UPDATE public.profiles SET full_name = 'Hostel Admin', role = 'Admin' WHERE email = 'admin@iiitl.ac.in';
-- UPDATE public.profiles SET full_name = 'Main Gate Security', role = 'Security' WHERE email = 'security@iiitl.ac.in';
-- UPDATE public.profiles SET full_name = 'Mess Committee', role = 'MessComitee' WHERE email = 'mess@iiitl.ac.in';

-- 1. Seed Block B & Block A rooms
INSERT INTO public.rooms (room_code, hostel_name, block, floor, capacity, status) VALUES
  ('B-102', 'Block B Hostel', 'Block B', 1, 2, 'allotted'),
  ('B-201', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-202', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-203', 'Block B Hostel', 'Block B', 2, 2, 'override'),
  ('B-204', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-205', 'Block B Hostel', 'Block B', 2, 2, 'vacant'),
  ('B-206', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-207', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-208', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-209', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-210', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-211', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-212', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-213', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-214', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-215', 'Block B Hostel', 'Block B', 2, 2, 'vacant'),
  ('B-216', 'Block B Hostel', 'Block B', 2, 2, 'override'),
  ('B-217', 'Block B Hostel', 'Block B', 2, 2, 'allotted'),
  ('B-315', 'Block B Hostel', 'Block B', 3, 2, 'allotted'),
  ('A-301', 'Block A Hostel', 'Block A', 3, 2, 'vacant')
ON CONFLICT (room_code) DO NOTHING;

-- 2. Seed allotment cycle
INSERT INTO public.allotment_cycles (semester, hostel_name, status)
VALUES ('2023-24', 'Block B Hostel', 'draft')
ON CONFLICT (semester) DO NOTHING;

-- 3. Seed today's mess menu
INSERT INTO public.mess_menus (menu_date, meal_type, items, serving_time) VALUES
  (CURRENT_DATE, 'Breakfast', 'Poha · Fruit', '8:00 AM'),
  (CURRENT_DATE, 'Lunch', 'Rajma · Rice', '12:45 PM'),
  (CURRENT_DATE, 'Dinner', 'Paneer masala · Dal tadka · Roti', '7:30 PM')
ON CONFLICT (menu_date, meal_type) DO NOTHING;

-- 4. Seed notices (skip if already seeded)
INSERT INTO public.notices (title, body, target_scope, category, is_pinned, author_label)
SELECT v.title, v.body, v.target_scope, v.category, v.is_pinned, v.author_label
FROM (VALUES
  ('Hostel fee receipt submission closes on 25 October', 'Submit semester hostel fee receipts on NEST before the deadline.', 'all_hostels', 'fees', true, 'Chief Warden'),
  ('Water tank cleaning: B-wing supply paused 10–12 AM tomorrow', 'Please store water in advance for the maintenance window.', 'Block B', 'maintenance', false, 'Warden, Block B'),
  ('Common room closes at 11:00 PM today', 'Routine inspection scheduled after closing.', 'Block B', 'general', false, 'Warden, Block B')
) AS v(title, body, target_scope, category, is_pinned, author_label)
WHERE NOT EXISTS (SELECT 1 FROM public.notices n WHERE n.title = v.title);

-- 5. Seed visitor logs (works even before Auth users are created)
INSERT INTO public.visitor_logs (visitor_name, visiting_student_label, relation, phone, shift_name)
SELECT v.visitor_name, v.visiting_student_label, v.relation, v.phone, 'Evening'
FROM (VALUES
  ('Ishita Rao', 'Meera Rao B-102', 'Mother', '98765 41230'),
  ('Vikram Mehta', 'Kabir Mehta B-209', 'Father', '98112 78451'),
  ('Priya Kulkarni', 'Neha Kulkarni B-315', 'Guardian', '99880 31567')
) AS v(visitor_name, visiting_student_label, relation, phone)
WHERE NOT EXISTS (SELECT 1 FROM public.visitor_logs vl WHERE vl.phone = v.phone AND vl.exit_time IS NULL);

-- 6. Conditionally seed user-linked records (Aarav, Rohan, Warden) if Auth profiles exist
DO $$
DECLARE
  v_aarav_id UUID;
  v_rohan_id UUID;
  v_warden_id UUID;
  v_cycle_id UUID;
  v_room_b214_id UUID;
  v_cmp_wifi_id UUID;
BEGIN
  SELECT id INTO v_aarav_id FROM public.profiles WHERE email = 'aarav.sharma@iiitl.ac.in';
  SELECT id INTO v_rohan_id FROM public.profiles WHERE email = 'rohan.verma@iiitl.ac.in';
  SELECT id INTO v_warden_id FROM public.profiles WHERE email = 'anil.singh@iiitl.ac.in';
  SELECT id INTO v_cycle_id FROM public.allotment_cycles WHERE semester = '2023-24';
  SELECT id INTO v_room_b214_id FROM public.rooms WHERE room_code = 'B-214';

  IF v_aarav_id IS NULL THEN
    RAISE NOTICE 'Skipped user-linked seed rows: create aarav.sharma@iiitl.ac.in in Authentication -> Users first, then re-run 03_seed.sql.';
    RETURN;
  END IF;

  -- Allot B-214 to Aarav (bed 1) and Rohan (bed 2, if created)
  IF v_cycle_id IS NOT NULL AND v_room_b214_id IS NOT NULL THEN
    INSERT INTO public.room_allotments (cycle_id, room_id, student_id, bed_number, allotment_type, status, allotment_reason)
    VALUES (
      v_cycle_id, v_room_b214_id, v_aarav_id, 1, 'algorithm', 'draft',
      'Matched 2nd-year CSE preference, Block B 2nd floor availability, and mutual roommate selection.'
    )
    ON CONFLICT DO NOTHING;

    IF v_rohan_id IS NOT NULL THEN
      INSERT INTO public.room_allotments (cycle_id, room_id, student_id, bed_number, allotment_type, status, allotment_reason)
      VALUES (
        v_cycle_id, v_room_b214_id, v_rohan_id, 2, 'algorithm', 'draft',
        'Matched 2nd-year CSE preference and mutual roommate selection with Aarav Sharma.'
      )
      ON CONFLICT DO NOTHING;
    END IF;
  END IF;

  -- Complaints for Aarav
  IF NOT EXISTS (SELECT 1 FROM public.complaints WHERE student_id = v_aarav_id) THEN
    INSERT INTO public.complaints (student_id, block, location, category, title, description, status, assigned_team_label, resolution_summary, resolved_at)
    VALUES
      (v_aarav_id, 'Block B', 'Block B Room B-214', 'Wi-Fi', 'Wi-Fi drops in B-wing', 'Connection disconnects every 15 minutes in 2nd floor B-wing.', 'in_progress', 'Campus Network Team', NULL, NULL),
      (v_aarav_id, 'Block B', 'Block B Room B-214', 'Electrical', 'Tube light flickering', 'Main ceiling tube light flickers continuously.', 'open', NULL, NULL, NULL),
      (v_aarav_id, 'Block B', 'Block B Washroom', 'Plumbing', 'Leaking tap, washroom', 'Tap drips constantly even when shut tight.', 'resolved', 'Campus Plumbing Team', 'Tap washer replaced', NOW() - INTERVAL '2 days');

    SELECT id INTO v_cmp_wifi_id
    FROM public.complaints
    WHERE student_id = v_aarav_id AND title = 'Wi-Fi drops in B-wing'
    LIMIT 1;

    IF v_cmp_wifi_id IS NOT NULL THEN
      INSERT INTO public.complaint_updates (complaint_id, author_id, author_label, message, status_snapshot)
      VALUES (
        v_cmp_wifi_id, v_warden_id, 'Campus Network Team',
        'Access point diagnostics started on 2nd floor B-wing.', 'in_progress'
      );
    END IF;
  END IF;

  -- Approved Home Visit leave for Aarav
  IF NOT EXISTS (SELECT 1 FROM public.leaves WHERE leave_code = 'NEST-LV-2841') THEN
    INSERT INTO public.leaves (
      leave_code, student_id, block, leave_type, reason, destination,
      emergency_contact_name, emergency_contact_phone,
      from_date, to_date, expected_return_at, status,
      reviewed_by, reviewed_at, qr_token
    )
    VALUES (
      'NEST-LV-2841', v_aarav_id, 'Block B', 'Home visit', 'Family visit over weekend',
      'Lucknow · Family home', 'Rakesh Sharma', '+91 80080 80080',
      CURRENT_DATE, CURRENT_DATE + 3, (CURRENT_DATE + 3) + TIME '20:00:00',
      'approved', v_warden_id, NOW(), gen_random_uuid()
    );
  END IF;

  -- Fee records for Aarav
  IF NOT EXISTS (SELECT 1 FROM public.fee_records WHERE receipt_number = 'HST-2023-418') THEN
    INSERT INTO public.fee_records (student_id, fee_type, title, period_label, amount, due_date, status, receipt_number, payment_method, paid_at)
    VALUES
      (v_aarav_id, 'hostel_fee', 'Hostel fee, this semester', '2023-24 Sem 1', 18000.00, CURRENT_DATE - 15, 'paid', 'HST-2023-418', 'UPI', NOW() - INTERVAL '20 days'),
      (v_aarav_id, 'mess_fee', 'Mess fee, October', 'October 2023', 4200.00, CURRENT_DATE + 7, 'pending', NULL, NULL, NULL);
  END IF;
END $$;
