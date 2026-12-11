# NEST — IIIT Lucknow Hostel Management System

**NEST** is a multi-role hostel operations web application built for **IIIT Lucknow** as a **1st-semester project by a team of 10 students** using HTML5, CSS3, Bootstrap 5, vanilla JavaScript, and Supabase. It connects students, wardens, hostel administrators, and gate security around one shared data layer.

---

## Features

- **Landing & Role Overview (`index.html`)** — Introduces NEST modules and role-specific workflows with direct entry to sign in.
- **Role-Based Authentication (`@iiitl.ac.in`)** — Supabase Auth email/password login, password reset support, `public.profiles` role verification, role-based dashboard routing, and page-level route guards (`script/auth.js`, `script/sign_in.js`).
- **Student Workspace** — View room & roommate allotment, daily mess menus & meal ratings, fee records/dues, notices, complaint tracking with private photo uploads (`complaint-photos` bucket) and resolution ratings (`pages/student_complaint.html`), and leave records with new leave requests (`pages/Leave_Record.html`).
- **Warden Console (`pages/Warden Dashboard.html`)** — Monitor block occupancy, approve or reject pending leave requests, review complaints by category, assign unassigned complaints to maintenance staff, and publish block notices.
- **Admin Room Allotment (`pages/admin room allotment.html`)** — Browse rooms on an interactive grid filtered by block, floor, and status (`All`, `Allotted`, `Admin override`, `Vacant`) and lock/unlock allotment cycles.
- **Main Gate Security Desk (`pages/gate_desk.html`)** — Log walk-in visitors, validate 10-digit phone numbers, track active visitors on campus, mark exits, verify outpasses, and record shift handovers.
- **Light & Dark Mode** — Global **Dark / Light** toggle in the header across all pages (`css/dark_mode.css` + `script/theme.js`), persisted in `localStorage` (`nest-theme`) with system preference fallback.

---

## Tech Stack

- **Frontend:** HTML5, CSS3, [Bootstrap 5.3.3](https://getbootstrap.com/), Bootstrap Icons, Iconify
- **Scripting:** Vanilla JavaScript (ES6+)
- **Backend & Database:** [Supabase](https://supabase.com/) (Authentication, PostgreSQL with Row-Level Security & RPC functions, Storage)

---

## Project Structure

```text
NEST/
├── index.html                          # Landing page (root entrypoint)
├── README.md                           # Project documentation
├── assets/
│   └── logo.png                        # Brand mark
├── css/
│   ├── admin room allotment.css
│   ├── dark_mode.css                   # Global dark theme & toggle styles
│   ├── gate_desk.css
│   ├── landing.css
│   ├── Leave_Record.css
│   ├── sign_in_page.css
│   ├── student_complaint.css
│   ├── Student_dashboard.css
│   └── Warden_Dashboard.css
├── database/
│   ├── 01_schema.sql                   # Tables, triggers & outpass RPC
│   ├── 02_rls_and_storage.sql          # Row-Level Security & storage policies
│   └── 03_seed.sql                     # Sample rooms, menus, notices & logs
├── pages/
│   ├── sign _in_ page.html             # Role-based sign-in & module preview
│   ├── Student_dashboard.html          # Student home dashboard
│   ├── student_complaint.html          # Raise, filter, track & rate complaints
│   ├── Leave_Record.html               # Leave history & apply-leave modal
│   ├── Warden Dashboard.html           # Warden block overview & approvals
│   ├── admin room allotment.html       # Admin room grid & cycle locking
│   └── gate_desk.html                  # Security visitor log & handover desk
└── script/
    ├── auth.js                         # Auth helpers, role redirects & route guards
    ├── db.js                           # Supabase query & RPC helpers (nestDB)
    ├── Leave_Record.js                 # Leave page interactions
    ├── sign_in.js                      # Sign-in form & password reset handlers
    ├── supabase.js                     # Supabase client initialization
    └── theme.js                        # Global light/dark theme toggle
```

---

## Supported Roles

| Role | Dashboard Route | Status |
| :--- | :--- | :--- |
| `Student` | `pages/Student_dashboard.html` | Active |
| `Warden` | `pages/Warden Dashboard.html` | Active |
| `Admin` | `pages/admin room allotment.html` | Active |
| `Security` | `pages/gate_desk.html` | Active |
| `MessCommittee` | — | Recognized in `public.profiles` & `script/auth.js` (dashboard planned) |

---

## About the Team

Built by **1st-semester students of IIIT Lucknow** as part of their first-semester web development project, **NEST** was collaboratively designed and developed by a **team of 10**:

- **Problem & Goal:** Replace fragmented hostel communication (chat groups, paper registers, and disconnected spreadsheets) with one unified, role-based portal for daily campus life.
- **Collaboration:** Built across dedicated frontend, UI/UX, theming, database schema, and Supabase integration modules, with each team member contributing to specific role views and shared components.
- **Built at:** Indian Institute of Information Technology, Lucknow (IIIT Lucknow) · 1st Semester Project.
