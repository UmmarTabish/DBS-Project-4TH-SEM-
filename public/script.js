'use strict';

// ── API ─────────────────────────────────────────────────────────────────────
const API = {
  async req(url, opts = {}) {
    const res = await fetch(url, { headers: { 'Content-Type': 'application/json' }, ...opts });
    const data = await res.json();
    if (!res.ok) throw new Error(data.error || 'Request failed.');
    return data;
  },
  get(u)    { return this.req(u); },
  post(u,b) { return this.req(u, { method:'POST', body: JSON.stringify(b) }); },
  del(u)    { return this.req(u, { method:'DELETE' }); }
};

// ── Toast ───────────────────────────────────────────────────────────────────
function toast(msg, type='success') {
  const el = document.createElement('div');
  el.className = `toast toast-${type}`;
  el.textContent = msg;
  document.getElementById('toast-container').appendChild(el);
  setTimeout(() => { el.classList.add('toast-exit'); el.addEventListener('animationend', () => el.remove()); }, 3000);
}

// ── Escape HTML ─────────────────────────────────────────────────────────────
function esc(s) { if (s == null) return '—'; const d = document.createElement('div'); d.textContent = s; return d.innerHTML; }

// ── Badge helper ────────────────────────────────────────────────────────────
function badge(status) {
  if (!status) return '—';
  const cls = {
    'Active':'badge-active','Expired':'badge-expired','Revoked':'badge-revoked',
    'Pending':'badge-pending','Approved':'badge-approved','Rejected':'badge-rejected','Completed':'badge-completed'
  }[status] || '';
  return `<span class="badge ${cls}">${esc(status)}</span>`;
}

// ── Tab Navigation ──────────────────────────────────────────────────────────
document.querySelectorAll('#tab-nav .tab').forEach(btn => {
  btn.addEventListener('click', () => {
    document.querySelectorAll('.tab').forEach(t => t.classList.remove('active'));
    document.querySelectorAll('.tab-content').forEach(t => t.classList.remove('active'));
    btn.classList.add('active');
    document.getElementById('tab-' + btn.dataset.tab).classList.add('active');
    loadTabData(btn.dataset.tab);
  });
});

function loadTabData(tab) {
  if (tab === 'dashboard') loadDashboard();
  if (tab === 'users') { loadAdminUsers(); loadEndUsers(); }
  if (tab === 'hardware') loadHardware();
  if (tab === 'logs') { loadRenewals(); loadNotifications(); loadAuditLog(); }
}

// ── Dropdown Loaders ────────────────────────────────────────────────────────
async function loadDropdowns() {
  try {
    const [sw, lic, dept, vendors, admins] = await Promise.all([
      API.get('/api/software'), API.get('/api/licenses'),
      API.get('/api/departments'), API.get('/api/vendors'),
      API.get('/api/admin-users')
    ]);

    fill('lic-software', sw, 'software_id', s => s.software_name);
    fill('lic-vendor', vendors, 'vendor_id', v => v.vendor_name);
    fill('alloc-license', lic, 'license_id', l => `${l.software_name} — ${l.license_key} [${l.status}]`);
    fill('ren-license', lic, 'license_id', l => `${l.software_name} — ${l.license_key}`);

    const deptIds = ['alloc-dept','adm-dept','eu-dept','hw-dept'];
    deptIds.forEach(id => fill(id, dept, 'dept_id', d => d.dept_name));

    const adminIds = ['alloc-admin','ren-admin'];
    adminIds.forEach(id => fill(id, admins, 'admin_id', a => `${a.username} (${a.role})`));
  } catch (e) { console.error('Dropdown error:', e); }
}

function fill(selectId, items, valKey, labelFn) {
  const sel = document.getElementById(selectId);
  if (!sel) return;
  const first = sel.options[0]?.textContent || '--';
  sel.innerHTML = `<option value="">${first}</option>`;
  items.forEach(item => {
    sel.innerHTML += `<option value="${item[valKey]}">${esc(labelFn(item))}</option>`;
  });
}

// ── Dashboard ───────────────────────────────────────────────────────────────
async function loadDashboard() {
  try {
    const rows = await API.get('/api/dashboard');
    const tbody = document.getElementById('dashboard-body');
    if (!rows.length) { tbody.innerHTML = '<tr><td colspan="11" class="empty">No allocations.</td></tr>'; return; }
    tbody.innerHTML = rows.map(r => `<tr>
      <td>${esc(r.department)}</td>
      <td>${esc(r.software)}</td>
      <td><span class="license-key">${esc(r.license_key)}</span></td>
      <td>${esc(r.license_type)}</td>
      <td>${esc(r.vendor_name)}</td>
      <td>${r.allocated_seats || '—'} / ${r.seats_allowed || '—'}</td>
      <td>${esc(r.expiry_date)}</td>
      <td>${badge(r.alloc_status)}</td>
      <td>${esc(r.allocated_on)}</td>
      <td>${r.total_cost != null ? r.total_cost.toLocaleString() : '—'}</td>
      <td><button class="btn-del" onclick="delAlloc(${r.alloc_id})">✕</button></td>
    </tr>`).join('');
  } catch (e) { toast('Failed to load dashboard', 'error'); }
}
window.delAlloc = async id => {
  try { await API.del(`/api/allocations/${id}`); toast('Removed.'); loadDashboard(); }
  catch (e) { toast(e.message, 'error'); }
};

// ── Admin Users ─────────────────────────────────────────────────────────────
async function loadAdminUsers() {
  try {
    const rows = await API.get('/api/admin-users');
    const tbody = document.getElementById('admin-body');
    if (!rows.length) { tbody.innerHTML = '<tr><td colspan="7" class="empty">No admin users.</td></tr>'; return; }
    tbody.innerHTML = rows.map(r => `<tr>
      <td>${r.admin_id}</td><td>${esc(r.username)}</td><td>${esc(r.full_name)}</td>
      <td>${esc(r.email)}</td><td>${esc(r.dept_name)}</td>
      <td>${badge(r.role === 'SuperAdmin' ? 'Approved' : r.role === 'DeptAdmin' ? 'Pending' : 'Completed').replace(/>.*</, `>${esc(r.role)}<`)}</td>
      <td>${r.is_active ? '✔' : '✘'}</td>
    </tr>`).join('');
  } catch (e) { console.error(e); }
}

// ── End Users ───────────────────────────────────────────────────────────────
async function loadEndUsers() {
  try {
    const rows = await API.get('/api/end-users');
    const tbody = document.getElementById('enduser-body');
    if (!rows.length) { tbody.innerHTML = '<tr><td colspan="7" class="empty">No end users.</td></tr>'; return; }
    tbody.innerHTML = rows.map(r => `<tr>
      <td>${r.user_id}</td><td>${esc(r.full_name)}</td><td>${esc(r.email)}</td>
      <td>${esc(r.dept_name)}</td><td>${esc(r.designation)}</td>
      <td>${esc(r.employee_id)}</td><td>${r.is_active ? '✔' : '✘'}</td>
    </tr>`).join('');
  } catch (e) { console.error(e); }
}

// ── Hardware ────────────────────────────────────────────────────────────────
async function loadHardware() {
  try {
    const rows = await API.get('/api/hardware');
    const tbody = document.getElementById('hardware-body');
    if (!rows.length) { tbody.innerHTML = '<tr><td colspan="12" class="empty">No hardware.</td></tr>'; return; }
    tbody.innerHTML = rows.map(r => `<tr>
      <td>${r.hardware_id}</td><td>${esc(r.hardware_name)}</td><td>${esc(r.hardware_type)}</td>
      <td>${esc(r.dept_name)}</td><td>${esc(r.model)}</td><td>${esc(r.manufacturer)}</td>
      <td>${r.ram_gb || '—'}</td><td>${r.storage_gb || '—'}</td><td>${r.cpu_cores || '—'}</td>
      <td>${r.has_gpu ? '✔' : '✘'}</td><td>${esc(r.ip_address)}</td>
      <td>${badge(r.status)}</td>
    </tr>`).join('');
  } catch (e) { console.error(e); }
}

// ── Audit Log ───────────────────────────────────────────────────────────────
async function loadAuditLog() {
  try {
    const rows = await API.get('/api/audit-log');
    const tbody = document.getElementById('audit-body');
    if (!rows.length) { tbody.innerHTML = '<tr><td colspan="9" class="empty">No log entries.</td></tr>'; return; }
    tbody.innerHTML = rows.map(r => `<tr>
      <td>${r.log_id}</td><td>${esc(r.admin_name || r.username)}</td><td>${esc(r.action_type)}</td>
      <td>${esc(r.entity_affected)}</td><td>${r.entity_id || '—'}</td>
      <td>${esc(r.old_value)}</td><td>${esc(r.new_value)}</td>
      <td>${esc(r.timestamp)}</td><td>${esc(r.ip_address)}</td>
    </tr>`).join('');
  } catch (e) { console.error(e); }
}

// ── Notifications ───────────────────────────────────────────────────────────
async function loadNotifications() {
  try {
    const rows = await API.get('/api/notifications');
    const tbody = document.getElementById('notif-body');
    if (!rows.length) { tbody.innerHTML = '<tr><td colspan="6" class="empty">No unread notifications.</td></tr>'; return; }
    tbody.innerHTML = rows.map(r => `<tr>
      <td>${r.notif_id}</td><td>${esc(r.notif_type)}</td><td>${esc(r.message)}</td>
      <td><span class="license-key">${esc(r.license_key)}</span></td>
      <td>${esc(r.channel)}</td><td>${esc(r.sent_at)}</td>
    </tr>`).join('');
  } catch (e) { console.error(e); }
}

// ── Renewal Requests ────────────────────────────────────────────────────────
async function loadRenewals() {
  try {
    const rows = await API.get('/api/renewal-requests');
    const tbody = document.getElementById('renewal-body');
    if (!rows.length) { tbody.innerHTML = '<tr><td colspan="9" class="empty">No renewal requests.</td></tr>'; return; }
    tbody.innerHTML = rows.map(r => `<tr>
      <td>${r.req_id}</td><td>${esc(r.software_name)}</td>
      <td><span class="license-key">${esc(r.license_key)}</span></td>
      <td>${esc(r.requested_by_username)}</td><td>${esc(r.requested_date)}</td>
      <td>${esc(r.required_by_date)}</td><td>${badge(r.status)}</td>
      <td>${esc(r.approved_by_username)}</td>
      <td>${r.new_cost_estimate != null ? r.new_cost_estimate.toLocaleString() : '—'}</td>
    </tr>`).join('');
  } catch (e) { console.error(e); }
}


// ============================================================================
// FORM SUBMISSIONS
// ============================================================================

// Department
document.getElementById('form-department').addEventListener('submit', async e => {
  e.preventDefault();
  try {
    await API.post('/api/departments', {
      dept_name: val('dept-name'), dept_code: val('dept-code'),
      floor_no: numVal('dept-floor'), building_name: val('dept-building'),
      dept_head: val('dept-head'), annual_sw_budget: numVal('dept-budget')
    });
    toast('Department added.'); e.target.reset(); loadDropdowns();
  } catch (err) { toast(err.message, 'error'); }
});

// Software
document.getElementById('form-software').addEventListener('submit', async e => {
  e.preventDefault();
  try {
    await API.post('/api/software', {
      software_name: val('sw-name'), category: val('sw-category'),
      version: val('sw-version'), platform: val('sw-platform')
    });
    toast('Software added.'); e.target.reset(); loadDropdowns();
  } catch (err) { toast(err.message, 'error'); }
});

// Vendor
document.getElementById('form-vendor').addEventListener('submit', async e => {
  e.preventDefault();
  try {
    await API.post('/api/vendors', {
      vendor_name: val('ven-name'), contact_person: val('ven-contact'),
      email: val('ven-email'), country: val('ven-country')
    });
    toast('Vendor added.'); e.target.reset(); loadDropdowns();
  } catch (err) { toast(err.message, 'error'); }
});

// License
document.getElementById('form-license').addEventListener('submit', async e => {
  e.preventDefault();
  try {
    await API.post('/api/licenses', {
      software_id: val('lic-software'), vendor_id: val('lic-vendor') || null,
      license_key: val('lic-key'), license_type: val('lic-type'),
      seats_allowed: numVal('lic-seats'), cost_per_seat: numVal('lic-cost'),
      purchase_date: val('lic-purchase'), expiry_date: val('lic-expiry'),
      status: val('lic-status')
    });
    toast('License added.'); e.target.reset(); loadDropdowns();
  } catch (err) { toast(err.message, 'error'); }
});

// Allocate
document.getElementById('form-allocate').addEventListener('submit', async e => {
  e.preventDefault();
  try {
    await API.post('/api/allocate', {
      license_id: val('alloc-license'), dept_id: val('alloc-dept'),
      allocated_by: val('alloc-admin') || null,
      allocated_seats: numVal('alloc-seats') || 1
    });
    toast('Allocated!'); e.target.reset(); loadDashboard();
  } catch (err) { toast(err.message, 'error'); }
});

// Admin User
document.getElementById('form-admin').addEventListener('submit', async e => {
  e.preventDefault();
  try {
    await API.post('/api/admin-users', {
      username: val('adm-username'), password_hash: val('adm-password'),
      full_name: val('adm-name'), email: val('adm-email'),
      dept_id: val('adm-dept') || null, role: val('adm-role')
    });
    toast('Admin added.'); e.target.reset(); loadAdminUsers(); loadDropdowns();
  } catch (err) { toast(err.message, 'error'); }
});

// End User
document.getElementById('form-enduser').addEventListener('submit', async e => {
  e.preventDefault();
  try {
    await API.post('/api/end-users', {
      full_name: val('eu-name'), email: val('eu-email'),
      dept_id: val('eu-dept') || null, designation: val('eu-desig'),
      employee_id: val('eu-empid')
    });
    toast('End user added.'); e.target.reset(); loadEndUsers();
  } catch (err) { toast(err.message, 'error'); }
});

// Hardware
document.getElementById('form-hardware').addEventListener('submit', async e => {
  e.preventDefault();
  try {
    await API.post('/api/hardware', {
      hardware_name: val('hw-name'), hardware_type: val('hw-type'),
      dept_id: val('hw-dept') || null, serial_no: val('hw-serial'),
      model: val('hw-model'), manufacturer: val('hw-manufacturer'),
      ram_gb: numVal('hw-ram'), storage_gb: numVal('hw-storage'),
      cpu_cores: numVal('hw-cpu'), ip_address: val('hw-ip')
    });
    toast('Hardware added.'); e.target.reset(); loadHardware();
  } catch (err) { toast(err.message, 'error'); }
});

// Renewal Request
document.getElementById('form-renewal').addEventListener('submit', async e => {
  e.preventDefault();
  try {
    await API.post('/api/renewal-requests', {
      license_id: val('ren-license'), requested_by: val('ren-admin'),
      required_by_date: val('ren-date'), new_cost_estimate: numVal('ren-cost'),
      justification: document.getElementById('ren-justify').value.trim()
    });
    toast('Renewal request submitted.'); e.target.reset(); loadRenewals();
  } catch (err) { toast(err.message, 'error'); }
});

// Refresh button
document.getElementById('btn-refresh').addEventListener('click', () => { loadDropdowns(); loadDashboard(); });

// ── Helpers ─────────────────────────────────────────────────────────────────
function val(id) { return document.getElementById(id).value.trim(); }
function numVal(id) { const v = val(id); return v ? Number(v) : null; }

// ── Init ────────────────────────────────────────────────────────────────────
document.addEventListener('DOMContentLoaded', () => {
  loadDropdowns();
  loadDashboard();
});
