const switchRole = document.querySelector('[data-uxm-link="Sign In & Role Preview"]');
const backBtn = document.querySelector('[data-uxm-link="Student Home Dashboard"]');

switchRole.addEventListener('click', function () {
    window.location.href = 'sign_in_page.html';
});

backBtn.addEventListener('click', function () {
    window.location.href = 'Student_dashboard.html';
});

backBtn.addEventListener('mouseenter', function () {
    backBtn.style.backgroundColor = '#E5E5E5';
    backBtn.style.borderColor = '#CFCFCF';
});

backBtn.addEventListener('mouseleave', function () {
    backBtn.style.backgroundColor = '';
    backBtn.style.borderColor = '';
});

const applyBtn = document.querySelector('.btn-nest');

applyBtn.addEventListener('click', function () {
    alert('Your request for another leave has been started. Please contact your Block B warden to complete it.');
});