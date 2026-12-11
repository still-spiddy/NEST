# NEST — IIIT Lucknow Hostel Management System

**NEST** is a multi-role hostel operations web application built for **IIIT Lucknow** as a **1st-semester project by a team of 10 students** using HTML, CSS, Bootstrap 5, vanilla JavaScript, and Supabase. It connects students, wardens, hostel administrators, and gate security around one shared data layer.

---

## Features

- **Role-Based Authentication (`@iiitl.ac.in`)** — Supabase Auth login with profile verification, role-specific dashboard routing, password reset support, and route protection (`script/auth.js`).
- **Student Workspace** — View room & roommate allotment, mess menu & meal ratings, fee receipts/dues, notices, complaint tracking with photo uploads and star ratings, and leave records with new leave applications.
- **Warden Console** — Monitor block occupancy, approve or reject pending leave requests, view active complaints by category, assign unassigned complaints to maintenance teams, and publish block notices.
- **Admin Room Allotment** — Filter rooms by block, floor, and status (`All`, `Allotted`, `Admin override`, `Vacant`) on an interactive room grid and lock/unlock allotment cycles.
- **Main Gate Security Desk** — Log walk-in visitors, validate 10-digit phone numbers, track active visitors inside the hostel, mark exits, and review shift handover summaries.
- **Interactive Dark Mode** — A **Dark / Light** toggle button in the top navigation bar of every page (`css/dark_mode.css` + `script/theme.js`), persisted in `localStorage` (`nest-theme`) with automatic system-preference fallback.

---

## Tech Stack

- **Frontend:** HTML5, CSS3, [Bootstrap 5.3.3](https://getbootstrap.com/), Bootstrap Icons, Iconify
- **Scripting:** Vanilla JavaScript (ES6+)
- **Backend & Database:** [Supabase](https://supabase.com/) (Authentication, PostgreSQL with Row-Level Security, Storage)

---

## Project Structure

```text
NEST/
├── index.html                      # Landing page (root entrypoint)
├── css/
│   ├── admin room allotment.css
│   ├── dark_mode.css
│   ├── gate_desk.css
│   ├── landing.css
│   ├── Leave_Record.css
│   ├── sign_in_page.css
│   ├── student_complaint.css
│   ├── Student_dashboard.css
│   └── Warden_Dashboard.css
├── database/
│   ├── 01_schema.sql
│   ├── 02_rls_and_storage.sql
│   └── 03_seed.sql
├── pages/
│   ├── sign _in_ page.html         # Role-based sign-in & module preview
│   ├── Student_dashboard.html      # Student home dashboard
│   ├── student_complaint.html      # Raise, filter, track & rate complaints
│   ├── Leave_Record.html           # Leave record & apply-leave modal
│   ├── Warden Dashboard.html       # Warden block overview & approvals
│   ├── admin room allotment.html   # Admin room grid & cycle locking
│   └── gate_desk.html              # Security visitor log & handover desk
└── script/
    ├── auth.js                     # Auth helpers, role redirects & route guards
    ├── db.js                       # Supabase queries & RPC helpers (nestDB)
    ├── Leave_Record.js
    ├── sign_in.js                  # Sign-in form & password reset handlers
    ├── supabase.js                 # Supabase client initialization
    └── theme.js                    # Global light/dark theme toggle
```

---


## Supported Roles

| Role | Dashboard Page |
| :--- | :--- |
| `Student` | `pages/Student_dashboard.html` |
| `Warden` | `pages/Warden Dashboard.html` |
| `Admin` | `pages/admin room allotment.html` |
| `Security` | `pages/gate_desk.html` |
| `MessCommittee` | Planned (`script/auth.js` recognizes the role) |

---

## About the Team

Built by **1st-semester students of IIIT Lucknow** as part of their first-semester web development project, **NEST** was collaboratively designed and developed by a **team of 10**:

- **Problem & Goal:** Replace fragmented hostel communication (chat groups, paper registers, and disconnected spreadsheets) with one unified, role-based portal for daily campus life.
- **Collaboration:** Built across dedicated frontend, UI/UX, theming, database schema, and Supabase integration modules, with each team member contributing to specific role views and shared components.
- **Built at:** Indian Institute of Information Technology, Lucknow (IIIT Lucknow) · 1st Semester Project.
