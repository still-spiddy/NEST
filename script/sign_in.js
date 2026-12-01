const loginForm = document.querySelector("#login_form");
const emailInput = document.querySelector("#emailInput");
const passwordInput = document.querySelector("#passwordInput");
const submitButton = document.querySelector("#loginSubmitBtn");
const authMessage = document.querySelector("#authMessage");
const forgotPasswordLink = document.querySelector("#forgotPasswordLink");

function showAuthMessage(message, type = "danger") {
    if (!authMessage) {
        alert(message);
        return;
    }

    authMessage.textContent = message;
    authMessage.className = `alert alert-${type} small py-2 px-3 mb-3`;
}

function clearAuthMessage() {
    if (!authMessage) return;
    authMessage.textContent = "";
    authMessage.className = "alert d-none small py-2 px-3 mb-3";
}

function setSubmittingState(isSubmitting) {
    if (!submitButton) return;
    submitButton.disabled = isSubmitting;
    submitButton.textContent = isSubmitting ? "Signing in..." : "Sign in to NEST";
}

function getSelectedRole() {
    const selected = document.querySelector('input[name="role-select"]:checked');
    return selected ? selected.value : "";
}

document.querySelectorAll('input[name="role-select"]').forEach((radio) => {
    radio.addEventListener("change", clearAuthMessage);
});

if (loginForm) {
    loginForm.addEventListener("submit", async function (event) {
        event.preventDefault();
        clearAuthMessage();

        const email = emailInput ? emailInput.value.trim() : "";
        const password = passwordInput ? passwordInput.value : "";
        const selectedRole = getSelectedRole();

        if (!isAllowedInstituteEmail(email)) {
            showAuthMessage("Use your @iiitl.ac.in email address.");
            emailInput?.focus();
            return;
        }

        if (!password) {
            showAuthMessage("Please enter your password.");
            passwordInput?.focus();
            return;
        }

        setSubmittingState(true);
        try {
            const result = await loginUser(email, password, selectedRole);
            if (!result.ok) {
                showAuthMessage(result.message || "Sign-in failed.");
            } else if (result.pendingDashboard && result.message) {
                showAuthMessage(result.message, "info");
            }
        } catch (err) {
            showAuthMessage("Unexpected error while signing in. Please try again.");
        } finally {
            setSubmittingState(false);
        }
    });
}

if (forgotPasswordLink) {
    forgotPasswordLink.addEventListener("click", async function (event) {
        event.preventDefault();
        clearAuthMessage();

        const email = emailInput ? emailInput.value.trim() : "";
        const result = await sendPasswordReset(email);
        showAuthMessage(result.message, result.ok ? "success" : "danger");
        if (!result.ok) {
            emailInput?.focus();
        }
    });
}
