const ALLOWED_EMAIL_REGEX = /^[^\s@]+@iiitl\.ac\.in$/i;

const SIGN_IN_PAGE = "sign _in_ page.html";

const ROLE_DASHBOARDS = {
    Student: "Student_dashboard.html",
    Warden: "Warden Dashboard.html",
    Admin: "admin room allotment.html",
    Security: "gate_desk.html",
};

/**
 * Normalizes legacy role spellings to canonical role names.
 * @param {string} role
 * @returns {string}
 */
function normalizeRole(role) {
    const trimmed = (role || "").trim();
    return trimmed === "MessComitee" ? "MessCommittee" : trimmed;
}

/**
 * Checks whether an email address belongs to the @iiitl.ac.in domain.
 * @param {string} email
 * @returns {boolean}
 */
function isAllowedInstituteEmail(email) {
    return ALLOWED_EMAIL_REGEX.test((email || "").trim());
}

/**
 * Resolves a page filename inside /pages/ from either /pages/* or root.
 * @param {string} filename
 * @returns {string | null}
 */
function getPageUrl(filename) {
    if (!filename) return null;
    const inPagesDir = /\/pages\//i.test(window.location.pathname);
    const relativePath = inPagesDir ? filename : `pages/${filename}`;
    return encodeURI(relativePath);
}

/**
 * Authenticates a user with Supabase and verifies their role in public.profiles.
 * Redirects to the corresponding role dashboard upon success.
 * @param {string} email
 * @param {string} password
 * @param {string} expectedRole
 * @returns {Promise<{ok: boolean, message?: string, profile?: object, pendingDashboard?: boolean}>}
 */
async function loginUser(email, password, expectedRole) {
    if (typeof supabaseClient === "undefined") {
        return {
            ok: false,
            message: "Authentication service failed to load. Please refresh and try again.",
        };
    }

    const normalizedEmail = (email || "").trim().toLowerCase();
    if (!isAllowedInstituteEmail(normalizedEmail)) {
        return {
            ok: false,
            message: "Please use your official @iiitl.ac.in email address.",
        };
    }

    if (!password) {
        return {
            ok: false,
            message: "Please enter your password.",
        };
    }

    if (!expectedRole) {
        return {
            ok: false,
            message: "Please select a role before signing in.",
        };
    }

    const { data, error } = await supabaseClient.auth.signInWithPassword({
        email: normalizedEmail,
        password: password,
    });

    if (error || !data?.user) {
        return {
            ok: false,
            message: error?.message || "Invalid email or password.",
        };
    }

    if (!isAllowedInstituteEmail(data.user.email)) {
        await supabaseClient.auth.signOut();
        return {
            ok: false,
            message: "Only @iiitl.ac.in accounts are permitted.",
        };
    }

    const { data: profile, error: profileError } = await supabaseClient
        .from("profiles")
        .select("id, full_name, role, assigned_block, department, year_of_study, emergency_contact_name, emergency_contact_phone")
        .eq("id", data.user.id)
        .maybeSingle();

    if (profileError) {
        await supabaseClient.auth.signOut();
        return {
            ok: false,
            message: "Unable to verify your role. Please check your profile permissions.",
        };
    }

    if (!profile) {
        await supabaseClient.auth.signOut();
        return {
            ok: false,
            message: "No profile record found for this account. Contact your hostel admin.",
        };
    }

    if (normalizeRole(profile.role) !== normalizeRole(expectedRole)) {
        await supabaseClient.auth.signOut();
        return {
            ok: false,
            message: "You are not authorized for this role login.",
        };
    }

    const canonicalRole = normalizeRole(profile.role);
    const dashboardFile = ROLE_DASHBOARDS[canonicalRole];
    const dashboardUrl = getPageUrl(dashboardFile);
    if (!dashboardUrl) {
        return {
            ok: true,
            pendingDashboard: true,
            profile: profile,
            message: `Signed in as ${profile.full_name} (${canonicalRole}), but the ${canonicalRole} dashboard is not available yet.`,
        };
    }

    window.location.href = dashboardUrl;
    return { ok: true, profile: profile };
}

/**
 * Sends a password reset email for an @iiitl.ac.in account.
 * @param {string} email
 * @returns {Promise<{ok: boolean, message: string}>}
 */
async function sendPasswordReset(email) {
    if (typeof supabaseClient === "undefined") {
        return {
            ok: false,
            message: "Authentication service failed to load. Please refresh and try again.",
        };
    }

    const normalizedEmail = (email || "").trim().toLowerCase();
    if (!isAllowedInstituteEmail(normalizedEmail)) {
        return {
            ok: false,
            message: "Enter your @iiitl.ac.in email first, then click Forgot password.",
        };
    }

    const { error } = await supabaseClient.auth.resetPasswordForEmail(normalizedEmail, {
        redirectTo: window.location.href,
    });

    if (error) {
        return { ok: false, message: error.message };
    }

    return {
        ok: true,
        message: `Password reset link sent to ${normalizedEmail}.`,
    };
}

/**
 * Signs out the current Supabase user and redirects to the sign-in page.
 */
async function logoutUser() {
    try {
        if (typeof supabaseClient !== "undefined") {
            await supabaseClient.auth.signOut();
        }
    } finally {
        window.location.href = getPageUrl(SIGN_IN_PAGE);
    }
}

/**
 * Guards a role-specific dashboard page and wires sign-out behavior.
 * @param {string} expectedRole
 * @param {{logoutSelector?: string, onAuthorized?: (profile: object, user: object) => void}} [options]
 */
async function protectDashboard(expectedRole, options = {}) {
    if (options.logoutSelector) {
        const logoutEl = document.querySelector(options.logoutSelector);
        if (logoutEl) {
            logoutEl.addEventListener("click", function (event) {
                event.preventDefault();
                logoutUser();
            });
        }
    }

    if (typeof supabaseClient === "undefined") {
        return;
    }

    const { data: sessionData, error: sessionError } = await supabaseClient.auth.getSession();
    const session = sessionData?.session;

    if (sessionError || !session?.user) {
        window.location.href = getPageUrl(SIGN_IN_PAGE);
        return;
    }

    const { data: profile, error: profileError } = await supabaseClient
        .from("profiles")
        .select("id, full_name, role, assigned_block, department, year_of_study, emergency_contact_name, emergency_contact_phone")
        .eq("id", session.user.id)
        .maybeSingle();

    if (profileError || !profile) {
        await logoutUser();
        return;
    }

    if (normalizeRole(profile.role) !== normalizeRole(expectedRole)) {
        const ownDashboard = getPageUrl(ROLE_DASHBOARDS[normalizeRole(profile.role)]);
        if (ownDashboard) {
            window.location.href = ownDashboard;
        } else {
            await logoutUser();
        }
        return;
    }

    if (typeof options.onAuthorized === "function") {
        options.onAuthorized(profile, session.user);
    }
}
