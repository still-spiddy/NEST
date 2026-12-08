/**
 * NEST Database Helper (uses global supabaseClient from script/supabase.js)
 */
const nestDB = {
  // --- Rooms & Allotment ---
  async getRoomGrid(block = null) {
    let query = supabaseClient
      .from("rooms")
      .select("id, room_code, hostel_name, block, floor, capacity, status, is_locked")
      .order("block")
      .order("floor")
      .order("room_code");

    if (block) {
      query = query.eq("block", block);
    }
    return query;
  },

  async setRoomsLocked(roomIds, isLocked) {
    return supabaseClient
      .from("rooms")
      .update({ is_locked: isLocked })
      .in("id", roomIds)
      .select();
  },

  async getMyRoom(studentId) {
    return supabaseClient
      .from("room_allotments")
      .select("id, cycle_id, room_id, bed_number, status, allotment_reason, rooms(room_code, block, floor)")
      .eq("student_id", studentId)
      .neq("status", "vacated")
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();
  },

  async getRoommates(roomId, cycleId, excludeStudentId) {
    return supabaseClient
      .from("room_allotments")
      .select("student_id, bed_number, profiles!room_allotments_student_id_fkey(full_name, department, year_of_study)")
      .eq("room_id", roomId)
      .eq("cycle_id", cycleId)
      .neq("status", "vacated")
      .neq("student_id", excludeStudentId);
  },

  async getBlockOccupancy(block = null) {
    let query = supabaseClient.from("v_block_occupancy").select("*");
    if (block) query = query.eq("block", block).maybeSingle();
    return query;
  },

  // --- Complaints ---
  async getMyComplaints(studentId) {
    return supabaseClient
      .from("complaints")
      .select("*, complaint_updates(*)")
      .eq("student_id", studentId)
      .order("created_at", { ascending: false });
  },

  async getBlockComplaints(block = null) {
    let query = supabaseClient
      .from("complaints")
      .select("*, complaint_updates(*)")
      .order("created_at", { ascending: false });
    if (block) query = query.eq("block", block);
    return query;
  },

  async createComplaint(payload) {
    return supabaseClient.from("complaints").insert(payload).select().single();
  },

  async addComplaintUpdate(complaintId, authorId, authorLabel, message, statusSnapshot = null) {
    return supabaseClient
      .from("complaint_updates")
      .insert({
        complaint_id: complaintId,
        author_id: authorId,
        author_label: authorLabel,
        message,
        status_snapshot: statusSnapshot,
      })
      .select()
      .single();
  },

  async assignComplaint(complaintId, assignedTeamLabel) {
    return supabaseClient
      .from("complaints")
      .update({ status: "in_progress", assigned_team_label: assignedTeamLabel })
      .eq("id", complaintId)
      .select()
      .single();
  },

  async rateComplaint(complaintId, rating, comment = null) {
    return supabaseClient
      .from("complaints")
      .update({ rating, rating_comment: comment })
      .eq("id", complaintId)
      .select()
      .single();
  },

  // --- Leaves & Gate QR Verification ---
  async getMyLeaves(studentId) {
    return supabaseClient
      .from("leaves")
      .select("*, reviewer:profiles!leaves_reviewed_by_fkey(full_name, assigned_block)")
      .eq("student_id", studentId)
      .order("created_at", { ascending: false });
  },

  async getBlockLeaves(block = null, status = null) {
    let query = supabaseClient
      .from("leaves")
      .select("*, student:profiles!leaves_student_id_fkey(full_name)")
      .order("created_at", { ascending: true });
    if (block) query = query.eq("block", block);
    if (status) query = query.eq("status", status);
    return query;
  },

  async applyLeave(payload) {
    return supabaseClient.from("leaves").insert(payload).select().single();
  },

  async reviewLeave(leaveId, status, reviewerId, rejectionReason = null) {
    return supabaseClient
      .from("leaves")
      .update({ status, reviewed_by: reviewerId, rejection_reason: rejectionReason })
      .eq("id", leaveId)
      .select()
      .single();
  },

  async scanOutpassQR(qrToken, action) {
    return supabaseClient.rpc("verify_and_scan_outpass", {
      p_qr_token: qrToken,
      p_action: action, // "check_out" or "check_in"
    });
  },

  // --- Visitor Log ---
  async getActiveVisitors() {
    return supabaseClient
      .from("visitor_logs")
      .select("*")
      .is("exit_time", null)
      .order("entry_time", { ascending: false });
  },

  async getTodayVisitorsCount() {
    const startOfDay = new Date();
    startOfDay.setHours(0, 0, 0, 0);
    return supabaseClient
      .from("visitor_logs")
      .select("id", { count: "exact", head: true })
      .gte("entry_time", startOfDay.toISOString());
  },

  async logVisitorEntry(payload) {
    return supabaseClient.from("visitor_logs").insert(payload).select().single();
  },

  async markVisitorExit(visitorLogId, guardId) {
    return supabaseClient
      .from("visitor_logs")
      .update({ exit_time: new Date().toISOString(), logged_out_by: guardId })
      .eq("id", visitorLogId)
      .select()
      .single();
  },

  // --- Mess, Fees, Notices ---
  async getMessMenu(dateISO) {
    return supabaseClient.from("mess_menus").select("*").eq("menu_date", dateISO);
  },

  async submitMessFeedback(menuId, studentId, rating, comment = null) {
    return supabaseClient
      .from("mess_feedback")
      .upsert(
        { menu_id: menuId, student_id: studentId, rating, comment },
        { onConflict: "menu_id,student_id" }
      )
      .select()
      .single();
  },

  async getMyFees(studentId) {
    return supabaseClient
      .from("fee_records")
      .select("*")
      .eq("student_id", studentId)
      .order("due_date", { ascending: true });
  },

  async getNotices() {
    return supabaseClient
      .from("notices")
      .select("*")
      .order("is_pinned", { ascending: false })
      .order("published_at", { ascending: false });
  },

  async postNotice(payload) {
    return supabaseClient.from("notices").insert(payload).select().single();
  },
};
