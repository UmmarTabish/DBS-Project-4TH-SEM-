// ============================================================================
// SOFTWARE LICENSE KEY VAULT — Express Backend (MySQL, 17 Tables)
// ============================================================================

const express = require('express');
const path    = require('path');
const mysql   = require('mysql2/promise');

const app  = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

// ── MySQL Connection Config ─────────────────────────────────────────────────
// CHANGE THESE to match your MySQL setup (XAMPP default: root / no password)
const DB_CONFIG = {
  host:     'localhost',
  user:     'root',
  password: '',           // <-- your MySQL password here (empty for XAMPP default)
  database: 'license_vault',
  port:     3306,
  multipleStatements: true
};

let pool;

// ── Helpers ─────────────────────────────────────────────────────────────────
async function queryAll(sql, params = []) {
  const [rows] = await pool.execute(sql, params);
  return rows;
}

async function runSql(sql, params = []) {
  const [result] = await pool.execute(sql, params);
  return { lastId: result.insertId, changes: result.affectedRows };
}

// ── Database Init ───────────────────────────────────────────────────────────
async function initDatabase() {
  try {
    pool = mysql.createPool(DB_CONFIG);
    // Test connection
    const conn = await pool.getConnection();
    console.log('✔  Connected to MySQL (database: license_vault)');
    conn.release();
  } catch (err) {
    console.error('\n❌  Could not connect to MySQL.\n');
    console.error('    Make sure:');
    console.error('    1. MySQL server is running (e.g. start XAMPP → MySQL)');
    console.error('    2. You have run mysql_schema.sql to create the database:');
    console.error('       mysql -u root -p < mysql_schema.sql');
    console.error('    3. DB_CONFIG in server.js matches your MySQL credentials.\n');
    console.error('    Error:', err.message, '\n');
    process.exit(1);
  }
}


// ============================================================================
//  API ROUTES
// ============================================================================

// ── Universities ────────────────────────────────────────────────────────────
app.get('/api/universities', async (_req, res) => {
  try { res.json(await queryAll('SELECT * FROM UNIVERSITY')); }
  catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Departments ─────────────────────────────────────────────────────────────
app.get('/api/departments', async (_req, res) => {
  try {
    res.json(await queryAll(
      `SELECT d.*, u.name AS university_name
       FROM DEPARTMENT d
       INNER JOIN UNIVERSITY u ON d.university_id = u.university_id
       ORDER BY d.dept_name`
    ));
  } catch (e) { res.status(500).json({ error: e.message }); }
});

app.post('/api/departments', async (req, res) => {
  const { dept_name, dept_code, floor_no, building_name, dept_head, annual_sw_budget } = req.body;
  if (!dept_name) return res.status(400).json({ error: 'dept_name is required.' });
  try {
    const { lastId } = await runSql(
      `INSERT INTO DEPARTMENT (university_id, dept_name, dept_code, floor_no, building_name, dept_head, annual_sw_budget)
       VALUES (1, ?, ?, ?, ?, ?, ?)`,
      [dept_name, dept_code || null, floor_no || null, building_name || null, dept_head || null, annual_sw_budget || null]
    );
    res.status(201).json({ message: 'Department created.', dept_id: lastId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Software ────────────────────────────────────────────────────────────────
app.get('/api/software', async (_req, res) => {
  try { res.json(await queryAll('SELECT * FROM SOFTWARE ORDER BY software_name')); }
  catch (e) { res.status(500).json({ error: e.message }); }
});

app.post('/api/software', async (req, res) => {
  const { software_name, category, version, platform, requires_hardware, is_open_source, official_website } = req.body;
  if (!software_name) return res.status(400).json({ error: 'software_name is required.' });
  try {
    const { lastId } = await runSql(
      `INSERT INTO SOFTWARE (software_name, category, version, platform, requires_hardware, is_open_source, official_website)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [software_name, category||null, version||null, platform||null, requires_hardware||0, is_open_source||0, official_website||null]
    );
    res.status(201).json({ message: 'Software registered.', software_id: lastId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Vendors ─────────────────────────────────────────────────────────────────
app.get('/api/vendors', async (_req, res) => {
  try { res.json(await queryAll('SELECT * FROM VENDOR ORDER BY vendor_name')); }
  catch (e) { res.status(500).json({ error: e.message }); }
});

app.post('/api/vendors', async (req, res) => {
  const { vendor_name, contact_person, email, country, support_url, contract_start, contract_end } = req.body;
  if (!vendor_name) return res.status(400).json({ error: 'vendor_name is required.' });
  try {
    const { lastId } = await runSql(
      `INSERT INTO VENDOR (vendor_name, contact_person, email, country, support_url, contract_start, contract_end)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [vendor_name, contact_person||null, email||null, country||null, support_url||null, contract_start||null, contract_end||null]
    );
    res.status(201).json({ message: 'Vendor added.', vendor_id: lastId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Licenses ────────────────────────────────────────────────────────────────
app.get('/api/licenses', async (_req, res) => {
  try {
    res.json(await queryAll(
      `SELECT l.license_id, l.license_key, l.expiry_date, l.status,
              l.license_type, l.seats_allowed, l.purchase_date,
              l.cost_per_seat, l.auto_renew,
              s.software_name, s.category,
              v.vendor_name,
              COALESCE((SELECT SUM(a.allocated_seats) FROM ALLOCATION a WHERE a.license_id = l.license_id AND a.status = 'Active'), 0) AS seats_used
       FROM LICENSE l
       INNER JOIN SOFTWARE s ON l.software_id = s.software_id
       LEFT  JOIN VENDOR v   ON l.vendor_id   = v.vendor_id
       ORDER BY s.software_name, l.license_id`
    ));
  } catch (e) { res.status(500).json({ error: e.message }); }
});

app.post('/api/licenses', async (req, res) => {
  const { software_id, license_key, expiry_date, status, vendor_id, license_type, seats_allowed, purchase_date, cost_per_seat, auto_renew } = req.body;
  if (!software_id || !license_key) return res.status(400).json({ error: 'software_id and license_key are required.' });
  try {
    const { lastId } = await runSql(
      `INSERT INTO LICENSE (software_id, license_key, expiry_date, status, vendor_id, license_type, seats_allowed, purchase_date, cost_per_seat, auto_renew)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [software_id, license_key, expiry_date||null, status||'Active', vendor_id||null, license_type||null, seats_allowed||null, purchase_date||null, cost_per_seat||null, auto_renew||0]
    );
    res.status(201).json({ message: 'License created.', license_id: lastId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Allocations ─────────────────────────────────────────────────────────────
app.post('/api/allocate', async (req, res) => {
  const { license_id, dept_id, allocated_by, allocated_seats } = req.body;
  if (!license_id || !dept_id) return res.status(400).json({ error: 'license_id and dept_id are required.' });
  try {
    const licRows = await queryAll('SELECT expiry_date FROM LICENSE WHERE license_id = ?', [license_id]);
    const licExpiry = licRows.length > 0 ? licRows[0].expiry_date : null;

    const { lastId } = await runSql(
      `INSERT INTO ALLOCATION (license_id, dept_id, allocation_date, allocated_by, allocated_seats, expiry_date, status)
       VALUES (?, ?, CURDATE(), ?, ?, ?, 'Active')`,
      [license_id, dept_id, allocated_by||null, allocated_seats||1, licExpiry]
    );
    res.status(201).json({ message: 'License allocated.', alloc_id: lastId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

app.delete('/api/allocations/:id', async (req, res) => {
  try {
    const { changes } = await runSql('DELETE FROM ALLOCATION WHERE alloc_id = ?', [Number(req.params.id)]);
    if (changes === 0) return res.status(404).json({ error: 'Not found.' });
    res.json({ message: 'Allocation removed.' });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Dashboard (uses stored procedure) ───────────────────────────────────────
app.get('/api/dashboard', async (_req, res) => {
  try {
    const [rows] = await pool.query('CALL sp_GetDashboard()');
    res.json(rows[0]);  // CALL returns [[rows], fields]
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Admin Users ─────────────────────────────────────────────────────────────
app.get('/api/admin-users', async (_req, res) => {
  try {
    res.json(await queryAll(
      `SELECT a.admin_id, a.username, a.full_name, a.email, a.role,
              a.is_active, a.two_fa_enabled, a.created_at,
              d.dept_name
       FROM ADMIN_USER a
       LEFT JOIN DEPARTMENT d ON a.dept_id = d.dept_id
       ORDER BY a.admin_id`
    ));
  } catch (e) { res.status(500).json({ error: e.message }); }
});

app.post('/api/admin-users', async (req, res) => {
  const { dept_id, username, password_hash, full_name, email, role } = req.body;
  if (!username || !password_hash) return res.status(400).json({ error: 'username and password_hash are required.' });
  try {
    const { lastId } = await runSql(
      `INSERT INTO ADMIN_USER (dept_id, username, password_hash, full_name, email, role)
       VALUES (?, ?, ?, ?, ?, ?)`,
      [dept_id||null, username, password_hash, full_name||null, email||null, role||'Viewer']
    );
    res.status(201).json({ message: 'Admin user created.', admin_id: lastId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── End Users ───────────────────────────────────────────────────────────────
app.get('/api/end-users', async (_req, res) => {
  try {
    res.json(await queryAll(
      `SELECT eu.*, d.dept_name
       FROM END_USER eu
       LEFT JOIN DEPARTMENT d ON eu.dept_id = d.dept_id
       ORDER BY eu.full_name`
    ));
  } catch (e) { res.status(500).json({ error: e.message }); }
});

app.post('/api/end-users', async (req, res) => {
  const { dept_id, full_name, email, designation, employee_id } = req.body;
  if (!full_name) return res.status(400).json({ error: 'full_name is required.' });
  try {
    const { lastId } = await runSql(
      `INSERT INTO END_USER (dept_id, full_name, email, designation, employee_id)
       VALUES (?, ?, ?, ?, ?)`,
      [dept_id||null, full_name, email||null, designation||null, employee_id||null]
    );
    res.status(201).json({ message: 'End user created.', user_id: lastId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Hardware ────────────────────────────────────────────────────────────────
app.get('/api/hardware', async (_req, res) => {
  try {
    res.json(await queryAll(
      `SELECT h.*, d.dept_name
       FROM HARDWARE h
       LEFT JOIN DEPARTMENT d ON h.dept_id = d.dept_id
       ORDER BY h.hardware_name`
    ));
  } catch (e) { res.status(500).json({ error: e.message }); }
});

app.post('/api/hardware', async (req, res) => {
  const { dept_id, hardware_name, hardware_type, serial_no, model, manufacturer, purchase_date, warranty_expiry, ip_address, mac_address, ram_gb, storage_gb, cpu_cores, has_gpu, status } = req.body;
  if (!hardware_name) return res.status(400).json({ error: 'hardware_name is required.' });
  try {
    const { lastId } = await runSql(
      `INSERT INTO HARDWARE (dept_id, hardware_name, hardware_type, serial_no, model, manufacturer, purchase_date, warranty_expiry, ip_address, mac_address, ram_gb, storage_gb, cpu_cores, has_gpu, status)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [dept_id||null, hardware_name, hardware_type||null, serial_no||null, model||null, manufacturer||null, purchase_date||null, warranty_expiry||null, ip_address||null, mac_address||null, ram_gb||null, storage_gb||null, cpu_cores||null, has_gpu||0, status||'Active']
    );
    res.status(201).json({ message: 'Hardware added.', hardware_id: lastId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Audit Log ───────────────────────────────────────────────────────────────
app.get('/api/audit-log', async (_req, res) => {
  try {
    res.json(await queryAll(
      `SELECT al.*, au.username, au.full_name AS admin_name
       FROM AUDIT_LOG al
       LEFT JOIN ADMIN_USER au ON al.admin_id = au.admin_id
       ORDER BY al.timestamp DESC
       LIMIT 100`
    ));
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Notifications ───────────────────────────────────────────────────────────
app.get('/api/notifications', async (_req, res) => {
  try {
    res.json(await queryAll(
      `SELECT n.*, au.username AS admin_username,
              l.license_key
       FROM NOTIFICATION n
       LEFT JOIN ADMIN_USER au ON n.admin_id   = au.admin_id
       LEFT JOIN LICENSE l     ON n.license_id  = l.license_id
       WHERE n.is_read = 0
       ORDER BY n.sent_at DESC`
    ));
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── Renewal Requests ────────────────────────────────────────────────────────
app.get('/api/renewal-requests', async (_req, res) => {
  try {
    res.json(await queryAll(
      `SELECT rr.*,
              l.license_key,
              s.software_name,
              req.username AS requested_by_username,
              apr.username AS approved_by_username
       FROM RENEWAL_REQUEST rr
       LEFT JOIN LICENSE l       ON rr.license_id   = l.license_id
       LEFT JOIN SOFTWARE s      ON l.software_id    = s.software_id
       LEFT JOIN ADMIN_USER req  ON rr.requested_by  = req.admin_id
       LEFT JOIN ADMIN_USER apr  ON rr.approved_by   = apr.admin_id
       ORDER BY rr.requested_date DESC`
    ));
  } catch (e) { res.status(500).json({ error: e.message }); }
});

app.post('/api/renewal-requests', async (req, res) => {
  const { license_id, requested_by, required_by_date, justification, new_cost_estimate } = req.body;
  if (!license_id || !requested_by) return res.status(400).json({ error: 'license_id and requested_by are required.' });
  try {
    const { lastId } = await runSql(
      `INSERT INTO RENEWAL_REQUEST (license_id, requested_by, required_by_date, justification, new_cost_estimate)
       VALUES (?, ?, ?, ?, ?)`,
      [license_id, requested_by, required_by_date||null, justification||null, new_cost_estimate||null]
    );
    res.status(201).json({ message: 'Renewal request submitted.', req_id: lastId });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ── SPA Fallback ────────────────────────────────────────────────────────────
app.get('*', (_req, res) => {
  res.sendFile(path.join(__dirname, 'public', 'index.html'));
});

// ── Start ───────────────────────────────────────────────────────────────────
initDatabase().then(() => {
  app.listen(PORT, () => {
    console.log(`\n🔑  License Key Vault running → http://localhost:${PORT}\n`);
  });
}).catch(err => { console.error('DB init failed:', err); process.exit(1); });
