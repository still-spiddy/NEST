/**
 * NEST Database Helper (uses global supabaseClient from script/supabase.js)
 */
const nestDB = {
  // --- Rooms & Allotment ---
  async getRoomGrid(block = "Block B") {
    return supabaseClient
      .from("rooms")
      .select("id, room_code, hostel_name, block, floor, capacity, status, is_locked")
      .eq("block", block)
      .order("floor")
      .order("room_code");
  },

  async getMyRoom(studentId) {
    return supabaseClient
      .from("room_allotments")
      .select("id, bed_number, status, allotment_reason, rooms(room_code, block, floor)")
      .eq("student_id", studentId)
      .neq("status", "vacated")
      .maybeSingle();
  },

  // --- Complaints ---
  async getMyComplaints(studentId) {
    return supabaseClient
      .from("complaints")
      .select("*, complaint_updates(*)")
      .eq("student_id", studentId)
      .order("created_at", { ascending: false });
  },

  async createComplaint(payload) {
    return supabaseClient.from("complaints").insert(payload).select().single();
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
};
