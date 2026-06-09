-- ============================================================================
-- SOFTWARE LICENSE KEY VAULT — MySQL Database Schema (17 Tables)
-- ============================================================================
-- Normalization: All tables satisfy Third Normal Form (3NF).
-- Foreign keys enforce referential integrity across the schema.
-- Stored Procedures handle complex business logic.
-- ============================================================================
-- ── DATABASE CREATION ───────────────────────────────────────────────────────
DROP DATABASE IF EXISTS license_vault;
CREATE DATABASE license_vault
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE license_vault;


-- ============================================================================
-- SECTION 1: TABLE CREATION (17 Tables)
-- ============================================================================

-- --------------------------------------------------------------------------
-- 1. UNIVERSITY
-- 1NF: All columns are atomic. No repeating groups.
-- 2NF: All non-key columns depend on the single PK university_id.
-- 3NF: No transitive dependencies.
-- --------------------------------------------------------------------------
CREATE TABLE UNIVERSITY (
    university_id    INT            PRIMARY KEY AUTO_INCREMENT,
    name             VARCHAR(200)   NOT NULL,
    location         VARCHAR(200),
    established_year INT,
    website          VARCHAR(255),
    contact_email    VARCHAR(100),
    phone_no         VARCHAR(30),
    total_budget     DECIMAL(15,2)
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 2. DEPARTMENT
-- 1NF: Atomic values only.
-- 2NF: Every column depends on dept_id (single-column PK).
-- 3NF: dept_head, floor_no, building_name describe the department directly.
-- --------------------------------------------------------------------------
CREATE TABLE DEPARTMENT (
    dept_id          INT            PRIMARY KEY AUTO_INCREMENT,
    university_id    INT            NOT NULL,
    dept_name        VARCHAR(100)   NOT NULL,
    dept_code        VARCHAR(10)    UNIQUE,
    floor_no         INT,
    building_name    VARCHAR(50),
    dept_head        VARCHAR(100),
    annual_sw_budget DECIMAL(12,2),

    FOREIGN KEY (university_id) REFERENCES UNIVERSITY(university_id)
        ON DELETE CASCADE
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 3. SOFTWARE
-- 1NF: Atomic values. Platform is a single value per row.
-- 2NF: All columns depend on software_id.
-- 3NF: No transitive dependencies.
-- --------------------------------------------------------------------------
CREATE TABLE SOFTWARE (
    software_id      INT            PRIMARY KEY AUTO_INCREMENT,
    software_name    VARCHAR(100)   NOT NULL,
    category         VARCHAR(50),
    version          VARCHAR(20),
    platform         ENUM('Windows','Linux','macOS','Cross-platform'),
    requires_hardware TINYINT       DEFAULT 0,
    is_open_source   TINYINT        DEFAULT 0,
    official_website VARCHAR(255)
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 4. VENDOR
-- 1NF: Atomic values. One vendor per row.
-- 2NF: All columns depend on vendor_id.
-- 3NF: No transitive dependencies.
-- --------------------------------------------------------------------------
CREATE TABLE VENDOR (
    vendor_id        INT            PRIMARY KEY AUTO_INCREMENT,
    vendor_name      VARCHAR(100)   NOT NULL,
    contact_person   VARCHAR(100),
    email            VARCHAR(100),
    country          VARCHAR(50),
    support_url      VARCHAR(255),
    contract_start   DATE,
    contract_end     DATE
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 5. ADMIN_USER
-- 1NF: Atomic values.
-- 2NF: All columns depend on admin_id.
-- 3NF: dept_id is a FK (not transitive).
-- --------------------------------------------------------------------------
CREATE TABLE ADMIN_USER (
    admin_id         INT            PRIMARY KEY AUTO_INCREMENT,
    dept_id          INT,
    username         VARCHAR(50)    NOT NULL UNIQUE,
    password_hash    VARCHAR(255)   NOT NULL,
    full_name        VARCHAR(100),
    email            VARCHAR(100)   UNIQUE,
    role             ENUM('SuperAdmin','DeptAdmin','Viewer') DEFAULT 'Viewer',
    is_active        TINYINT        DEFAULT 1,
    two_fa_enabled   TINYINT        DEFAULT 0,
    created_at       DATETIME       DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (dept_id) REFERENCES DEPARTMENT(dept_id)
        ON DELETE SET NULL
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 6. LICENSE
-- 1NF: Atomic values. Each license key is one row.
-- 2NF: All columns depend on license_id.
-- 3NF: vendor info is in VENDOR table (no transitive dependency).
--       seats_used is computed dynamically, NOT stored.
--       total_cost = seats_allowed * cost_per_seat, also computed dynamically.
-- --------------------------------------------------------------------------
CREATE TABLE LICENSE (
    license_id       INT            PRIMARY KEY AUTO_INCREMENT,
    software_id      INT            NOT NULL,
    license_key      VARCHAR(50)    NOT NULL,
    expiry_date      DATE,
    status           VARCHAR(20)    DEFAULT 'Active',
    vendor_id        INT,
    license_type     ENUM('Perpetual','Subscription','Trial','Academic','Volume','OEM'),
    seats_allowed    INT,
    purchase_date    DATE,
    cost_per_seat    DECIMAL(10,2),
    auto_renew       TINYINT        DEFAULT 0,

    FOREIGN KEY (software_id) REFERENCES SOFTWARE(software_id) ON DELETE CASCADE,
    FOREIGN KEY (vendor_id)   REFERENCES VENDOR(vendor_id)     ON DELETE SET NULL
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 7. ALLOCATION
-- 1NF: Atomic values.
-- 2NF: All columns depend on alloc_id.
-- 3NF: allocated_by references ADMIN_USER (no transitive dependency).
-- --------------------------------------------------------------------------
CREATE TABLE ALLOCATION (
    alloc_id         INT            PRIMARY KEY AUTO_INCREMENT,
    license_id       INT            NOT NULL,
    dept_id          INT            NOT NULL,
    allocation_date  DATE,
    allocated_by     INT,
    allocated_seats  INT,
    expiry_date      DATE,
    status           ENUM('Active','Expired','Revoked') DEFAULT 'Active',

    FOREIGN KEY (license_id)   REFERENCES LICENSE(license_id)       ON DELETE CASCADE,
    FOREIGN KEY (dept_id)      REFERENCES DEPARTMENT(dept_id)       ON DELETE CASCADE,
    FOREIGN KEY (allocated_by) REFERENCES ADMIN_USER(admin_id)      ON DELETE SET NULL
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 8. VENDOR_PLATFORM
-- 1NF: One platform per row (decomposed from a potential multi-value column).
-- 2NF: Both columns depend on vp_id.
-- 3NF: vendor_id is a FK, not a transitive dependency.
-- --------------------------------------------------------------------------
CREATE TABLE VENDOR_PLATFORM (
    vp_id            INT            PRIMARY KEY AUTO_INCREMENT,
    vendor_id        INT            NOT NULL,
    platform         VARCHAR(30)    NOT NULL,

    FOREIGN KEY (vendor_id) REFERENCES VENDOR(vendor_id) ON DELETE CASCADE
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 9. SOFTWARE_OS
-- 1NF: One OS per row — avoids storing comma-separated OS lists.
-- 2NF: All columns depend on so_id.
-- 3NF: No transitive dependencies.
-- --------------------------------------------------------------------------
CREATE TABLE SOFTWARE_OS (
    so_id            INT            PRIMARY KEY AUTO_INCREMENT,
    software_id      INT            NOT NULL,
    os_name          VARCHAR(50)    NOT NULL,

    FOREIGN KEY (software_id) REFERENCES SOFTWARE(software_id) ON DELETE CASCADE
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 10. DEPT_CONTACT
-- 1NF: One contact per row.
-- 2NF: All columns depend on contact_id.
-- 3NF: Separated from DEPARTMENT to allow multiple contacts per dept.
-- --------------------------------------------------------------------------
CREATE TABLE DEPT_CONTACT (
    contact_id       INT            PRIMARY KEY AUTO_INCREMENT,
    dept_id          INT            NOT NULL,
    email            VARCHAR(100),
    contact_type     ENUM('Primary','Secondary'),

    FOREIGN KEY (dept_id) REFERENCES DEPARTMENT(dept_id) ON DELETE CASCADE
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 11. END_USER
-- 1NF: Atomic values. One user per row.
-- 2NF: All columns depend on user_id.
-- 3NF: dept_id is a FK. Designation describes the user, not the department.
-- --------------------------------------------------------------------------
CREATE TABLE END_USER (
    user_id          INT            PRIMARY KEY AUTO_INCREMENT,
    dept_id          INT,
    full_name        VARCHAR(100)   NOT NULL,
    email            VARCHAR(100)   UNIQUE,
    designation      ENUM('Faculty','Staff','Student','LabTech'),
    employee_id      VARCHAR(20)    UNIQUE,
    is_active        TINYINT        DEFAULT 1,
    registered_date  DATE           DEFAULT (CURDATE()),

    FOREIGN KEY (dept_id) REFERENCES DEPARTMENT(dept_id) ON DELETE SET NULL
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 12. HARDWARE
-- 1NF: Atomic values. One device per row.
-- 2NF: All columns depend on hardware_id.
-- 3NF: dept_id is a FK. Hardware specs describe the device directly.
-- --------------------------------------------------------------------------
CREATE TABLE HARDWARE (
    hardware_id      INT            PRIMARY KEY AUTO_INCREMENT,
    dept_id          INT,
    hardware_name    VARCHAR(100)   NOT NULL,
    hardware_type    ENUM('Server','Workstation','GPU_Node','Network_Device','Peripheral'),
    serial_no        VARCHAR(50)    UNIQUE,
    model            VARCHAR(100),
    manufacturer     VARCHAR(50),
    purchase_date    DATE,
    warranty_expiry  DATE,
    ip_address       VARCHAR(45)    UNIQUE,
    mac_address      VARCHAR(17)    UNIQUE,
    ram_gb           INT,
    storage_gb       INT,
    cpu_cores        INT,
    has_gpu          TINYINT        DEFAULT 0,
    status           ENUM('Active','Inactive','Maintenance') DEFAULT 'Active',

    FOREIGN KEY (dept_id) REFERENCES DEPARTMENT(dept_id) ON DELETE SET NULL
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 13. SW_HW_REQUIREMENT
-- 1NF: One requirement mapping per row.
-- 2NF: All columns depend on req_id.
-- 3NF: Separates hardware requirements from SOFTWARE table.
-- --------------------------------------------------------------------------
CREATE TABLE SW_HW_REQUIREMENT (
    req_id           INT            PRIMARY KEY AUTO_INCREMENT,
    software_id      INT            NOT NULL,
    hardware_id      INT            NOT NULL,
    min_ram_gb       INT,
    min_storage_gb   INT,
    min_cpu_cores    INT,
    gpu_required     TINYINT        DEFAULT 0,
    notes            TEXT,

    FOREIGN KEY (software_id) REFERENCES SOFTWARE(software_id) ON DELETE CASCADE,
    FOREIGN KEY (hardware_id) REFERENCES HARDWARE(hardware_id) ON DELETE CASCADE
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 14. LICENSE_USAGE
-- 1NF: One activation record per row.
-- 2NF: All columns depend on usage_id.
-- 3NF: alloc_id, user_id, hardware_id are FKs — no transitive deps.
-- --------------------------------------------------------------------------
CREATE TABLE LICENSE_USAGE (
    usage_id           INT            PRIMARY KEY AUTO_INCREMENT,
    alloc_id           INT            NOT NULL,
    user_id            INT,
    hardware_id        INT,
    activation_date    DATE,
    last_used          DATE,
    status             ENUM('Active','Revoked','Transferred') DEFAULT 'Active',
    machine_fingerprint VARCHAR(50),
    activation_method  ENUM('Online','Offline','KeyFile'),

    FOREIGN KEY (alloc_id)    REFERENCES ALLOCATION(alloc_id)   ON DELETE CASCADE,
    FOREIGN KEY (user_id)     REFERENCES END_USER(user_id)      ON DELETE SET NULL,
    FOREIGN KEY (hardware_id) REFERENCES HARDWARE(hardware_id)  ON DELETE SET NULL
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 15. AUDIT_LOG
-- 1NF: Atomic values. One log entry per row.
-- 2NF: All columns depend on log_id.
-- 3NF: admin_id is a FK.
-- --------------------------------------------------------------------------
CREATE TABLE AUDIT_LOG (
    log_id           INT            PRIMARY KEY AUTO_INCREMENT,
    admin_id         INT,
    action_type      ENUM('ADD','UPDATE','DELETE','ACTIVATE','REVOKE','LOGIN'),
    entity_affected  VARCHAR(50),
    entity_id        INT,
    old_value        TEXT,
    new_value        TEXT,
    timestamp        DATETIME       DEFAULT CURRENT_TIMESTAMP,
    ip_address       VARCHAR(45),

    FOREIGN KEY (admin_id) REFERENCES ADMIN_USER(admin_id) ON DELETE SET NULL
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 16. NOTIFICATION
-- 1NF: Atomic values. One notification per row.
-- 2NF: All columns depend on notif_id.
-- 3NF: admin_id and license_id are FKs.
-- --------------------------------------------------------------------------
CREATE TABLE NOTIFICATION (
    notif_id         INT            PRIMARY KEY AUTO_INCREMENT,
    admin_id         INT,
    license_id       INT,
    notif_type       ENUM('ExpiryWarning','OverUsage','NewLicense','HardwareMismatch','SystemAlert'),
    message          TEXT,
    sent_at          DATETIME       DEFAULT CURRENT_TIMESTAMP,
    is_read          TINYINT        DEFAULT 0,
    channel          ENUM('Email','Dashboard','SMS'),

    FOREIGN KEY (admin_id)   REFERENCES ADMIN_USER(admin_id)  ON DELETE SET NULL,
    FOREIGN KEY (license_id) REFERENCES LICENSE(license_id)   ON DELETE SET NULL
) ENGINE=InnoDB;


-- --------------------------------------------------------------------------
-- 17. RENEWAL_REQUEST
-- 1NF: Atomic values. One request per row.
-- 2NF: All columns depend on req_id.
-- 3NF: requested_by and approved_by are FKs to ADMIN_USER.
-- --------------------------------------------------------------------------
CREATE TABLE RENEWAL_REQUEST (
    req_id             INT            PRIMARY KEY AUTO_INCREMENT,
    license_id         INT,
    requested_by       INT,
    requested_date     DATE           DEFAULT (CURDATE()),
    required_by_date   DATE,
    justification      TEXT,
    status             ENUM('Pending','Approved','Rejected','Completed') DEFAULT 'Pending',
    approved_by        INT,
    approved_date      DATE,
    new_cost_estimate  DECIMAL(10,2),

    FOREIGN KEY (license_id)   REFERENCES LICENSE(license_id)     ON DELETE SET NULL,
    FOREIGN KEY (requested_by) REFERENCES ADMIN_USER(admin_id)    ON DELETE SET NULL,
    FOREIGN KEY (approved_by)  REFERENCES ADMIN_USER(admin_id)    ON DELETE SET NULL
) ENGINE=InnoDB;


-- ============================================================================
-- SECTION 2: SEED DATA INSERTION
-- ============================================================================

-- University
INSERT INTO UNIVERSITY (university_id, name, location, established_year, website, contact_email, phone_no, total_budget)
VALUES (1, 'University of Engineering and Technology, Taxila', 'Taxila, Punjab, Pakistan', 1993, 'https://www.uettaxila.edu.pk', 'info@uettaxila.edu.pk', '+92-51-9047401', 50000000.00);

-- Vendors
INSERT INTO VENDOR (vendor_id, vendor_name, contact_person, email, country, support_url, contract_start, contract_end) VALUES
(1, 'MathWorks',  'John Smith',    'sales@mathworks.com',  'USA', 'https://mathworks.com/support',  '2025-01-01', '2027-12-31'),
(2, 'Microsoft',  'Jane Wilson',   'edu@microsoft.com',    'USA', 'https://support.microsoft.com',  '2025-06-01', '2027-05-31'),
(3, 'Adobe',      'Mark Lee',      'sales@adobe.com',      'USA', 'https://helpx.adobe.com',        '2025-03-01', '2026-12-31'),
(4, 'Autodesk',   'Sara Ahmed',    'edu@autodesk.com',     'USA', 'https://autodesk.com/support',   '2025-01-01', '2027-06-30'),
(5, 'IBM',        'Ali Hassan',    'support@ibm.com',      'USA', 'https://ibm.com/support',        '2025-04-01', '2027-03-31');

-- Departments
INSERT INTO DEPARTMENT (dept_id, university_id, dept_name, dept_code, floor_no, building_name, dept_head, annual_sw_budget) VALUES
(1, 1, 'Computer Science',       'CS',   2, 'Block A', 'Dr. Ahmad Raza',    500000.00),
(2, 1, 'Electrical Engineering', 'EE',   1, 'Block B', 'Dr. Fatima Noor',   400000.00),
(3, 1, 'Mechanical Engineering', 'ME',   3, 'Block C', 'Dr. Usman Tariq',   350000.00),
(4, 1, 'Business Administration','BA',   1, 'Block D', 'Dr. Ayesha Malik',  200000.00),
(5, 1, 'Mathematics',            'MATH', 2, 'Block A', 'Dr. Hassan Ali',    250000.00);

-- Software
INSERT INTO SOFTWARE (software_id, software_name, category, version, platform, requires_hardware, is_open_source, official_website) VALUES
(1, 'MATLAB',                   'Engineering',   'R2025a', 'Cross-platform', 1, 0, 'https://mathworks.com'),
(2, 'Microsoft Office 365',     'Productivity',  '2025',   'Windows',        0, 0, 'https://office.com'),
(3, 'Adobe Creative Cloud',     'Design',        '2025',   'Cross-platform', 1, 0, 'https://adobe.com'),
(4, 'AutoCAD',                  'Engineering',   '2026',   'Windows',        1, 0, 'https://autodesk.com'),
(5, 'SPSS Statistics',          'Analytics',     'v29',    'Cross-platform', 0, 0, 'https://ibm.com/spss'),
(6, 'Visual Studio Enterprise', 'Development',   '2025',   'Windows',        0, 0, 'https://visualstudio.com'),
(7, 'Tableau Desktop',          'Analytics',     '2025.1', 'Cross-platform', 0, 0, 'https://tableau.com');

-- Admin Users (password_hash is a placeholder — no real auth)
INSERT INTO ADMIN_USER (admin_id, dept_id, username, password_hash, full_name, email, role, is_active) VALUES
(1, NULL, 'superadmin', '$2b$10$placeholder_hash_superadmin', 'System Administrator', 'admin@uettaxila.edu.pk',      'SuperAdmin', 1),
(2, 1,    'cs_admin',   '$2b$10$placeholder_hash_cs_admin',   'Dr. Ahmad Raza',       'ahmad.raza@uettaxila.edu.pk', 'DeptAdmin',  1),
(3, 2,    'ee_admin',   '$2b$10$placeholder_hash_ee_admin',   'Dr. Fatima Noor',      'fatima.noor@uettaxila.edu.pk','DeptAdmin',  1),
(4, 5,    'math_viewer','$2b$10$placeholder_hash_viewer',     'Hassan Ali',           'hassan.ali@uettaxila.edu.pk', 'Viewer',     1);

-- End Users
INSERT INTO END_USER (user_id, dept_id, full_name, email, designation, employee_id, is_active) VALUES
(1, 1, 'Dr. Bilal Mahmood',  'bilal.m@uettaxila.edu.pk',  'Faculty',  'FAC-CS-001',  1),
(2, 1, 'Sara Khan',          'sara.k@uettaxila.edu.pk',   'Student',  'STU-CS-042',  1),
(3, 2, 'Prof. Zain Ul Abdin','zain.a@uettaxila.edu.pk',   'Faculty',  'FAC-EE-003',  1),
(4, 3, 'Usman Ghani',        'usman.g@uettaxila.edu.pk',  'LabTech',  'LT-ME-001',   1),
(5, 5, 'Fatima Zahra',        'fatima.z@uettaxila.edu.pk', 'Staff',    'STF-MATH-002', 1);

-- Hardware
INSERT INTO HARDWARE (hardware_id, dept_id, hardware_name, hardware_type, serial_no, model, manufacturer, purchase_date, warranty_expiry, ip_address, mac_address, ram_gb, storage_gb, cpu_cores, has_gpu, status) VALUES
(1, 1, 'CS Lab Server',     'Server',      'SRV-CS-001',  'PowerEdge R750',  'Dell',   '2024-06-15', '2027-06-15', '192.168.1.10', 'AA:BB:CC:11:22:33', 64,  2000, 32, 1, 'Active'),
(2, 2, 'EE Workstation 1',  'Workstation', 'WRK-EE-001',  'Precision 5860',  'Dell',   '2024-09-01', '2027-09-01', '192.168.1.20', 'AA:BB:CC:44:55:66', 32,  1000, 16, 1, 'Active'),
(3, 1, 'GPU Node 1',        'GPU_Node',    'GPU-CS-001',  'DGX Station A100','NVIDIA', '2025-01-10', '2028-01-10', '192.168.1.30', 'AA:BB:CC:77:88:99', 128, 4000, 64, 1, 'Active'),
(4, 1, 'CS Lab PC 01',      'Workstation', 'WRK-CS-001',  'OptiPlex 7090',   'Dell',   '2023-03-20', '2026-03-20', '192.168.1.40', 'AA:BB:CC:AA:BB:CC', 16,  512,  8,  0, 'Active'),
(5, 5, 'Math Dept Server',  'Server',      'SRV-MATH-001','ProLiant DL380',  'HP',     '2024-11-01', '2027-11-01', '192.168.1.50', 'AA:BB:CC:DD:EE:FF', 32,  1000, 16, 0, 'Active');

-- Licenses
INSERT INTO LICENSE (license_id, software_id, license_key, expiry_date, status, vendor_id, license_type, seats_allowed, purchase_date, cost_per_seat, auto_renew) VALUES
(1,  1, 'MAT-2026-A1B2-C3D4',  '2027-03-15', 'Active',  1, 'Academic',     50,  '2026-01-01', 150.00, 1),
(2,  1, 'MAT-2025-E5F6-G7H8',  '2025-12-01', 'Expired', 1, 'Academic',     30,  '2024-12-01', 150.00, 0),
(3,  2, 'O365-UNIV-X9Y0-Z1A2', '2027-08-20', 'Active',  2, 'Volume',       200, '2025-08-20', 12.00,  1),
(4,  2, 'O365-UNIV-B3C4-D5E6', '2027-08-20', 'Active',  2, 'Volume',       200, '2025-08-20', 12.00,  1),
(5,  3, 'ADBE-CC-F7G8-H9I0',   '2026-11-30', 'Active',  3, 'Subscription', 25,  '2025-12-01', 55.00,  1),
(6,  4, 'ACAD-2026-J1K2-L3M4', '2027-01-10', 'Active',  4, 'Academic',     40,  '2026-01-10', 100.00, 1),
(7,  4, 'ACAD-2024-N5O6-P7Q8', '2025-06-30', 'Expired', 4, 'Academic',     40,  '2024-01-10', 100.00, 0),
(8,  5, 'SPSS-STAT-R9S0-T1U2', '2027-05-01', 'Active',  5, 'Academic',     30,  '2026-05-01', 80.00,  0),
(9,  6, 'VS-ENT-V3W4-X5Y6',    '2027-09-15', 'Active',  2, 'Volume',       100, '2025-09-15', 45.00,  1),
(10, 7, 'TAB-DSK-Z7A8-B9C0',   '2026-12-31', 'Active',  NULL, 'Subscription', 15, '2026-01-01', 70.00, 0);

-- Allocations
INSERT INTO ALLOCATION (alloc_id, license_id, dept_id, allocation_date, allocated_by, allocated_seats, expiry_date, status) VALUES
(1,  1,  1, '2026-01-15', 1, 15, '2027-03-15', 'Active'),
(2,  3,  1, '2026-01-15', 1, 50, '2027-08-20', 'Active'),
(3,  9,  1, '2026-02-01', 2, 30, '2027-09-15', 'Active'),
(4,  6,  2, '2026-01-20', 3, 10, '2027-01-10', 'Active'),
(5,  4,  2, '2026-01-20', 3, 40, '2027-08-20', 'Active'),
(6,  2,  3, '2026-03-10', 1, 10, '2025-12-01', 'Expired'),
(7,  7,  3, '2026-03-10', 1, 10, '2025-06-30', 'Expired'),
(8,  10, 4, '2026-04-01', 1, 5,  '2026-12-31', 'Active'),
(9,  8,  5, '2026-02-15', 4, 10, '2027-05-01', 'Active'),
(10, 5,  1, '2026-05-01', 2, 10, '2026-11-30', 'Active');

-- Vendor Platforms
INSERT INTO VENDOR_PLATFORM (vp_id, vendor_id, platform) VALUES
(1, 1, 'Windows'), (2, 1, 'Linux'), (3, 1, 'macOS'),
(4, 2, 'Windows'), (5, 3, 'Windows');

-- Software OS Support
INSERT INTO SOFTWARE_OS (so_id, software_id, os_name) VALUES
(1, 1, 'Windows 10/11'), (2, 1, 'Ubuntu 22.04'),
(3, 2, 'Windows 10/11'), (4, 3, 'Windows 10/11'),
(5, 4, 'Windows 10/11');

-- Department Contacts
INSERT INTO DEPT_CONTACT (contact_id, dept_id, email, contact_type) VALUES
(1, 1, 'cs.office@uettaxila.edu.pk',   'Primary'),
(2, 1, 'cs.lab@uettaxila.edu.pk',      'Secondary'),
(3, 2, 'ee.office@uettaxila.edu.pk',   'Primary'),
(4, 3, 'me.office@uettaxila.edu.pk',   'Primary'),
(5, 5, 'math.office@uettaxila.edu.pk', 'Primary');

-- SW-HW Requirements
INSERT INTO SW_HW_REQUIREMENT (req_id, software_id, hardware_id, min_ram_gb, min_storage_gb, min_cpu_cores, gpu_required, notes) VALUES
(1, 1, 4, 8,  20,  4, 0, 'MATLAB base install; GPU needed for Parallel Computing Toolbox'),
(2, 4, 2, 16, 50,  8, 1, 'AutoCAD 3D rendering requires dedicated GPU'),
(3, 3, 4, 8,  30,  4, 0, 'Adobe CC basic suite — Premiere Pro needs GPU for rendering');

-- License Usage
INSERT INTO LICENSE_USAGE (usage_id, alloc_id, user_id, hardware_id, activation_date, last_used, status, machine_fingerprint, activation_method) VALUES
(1, 1, 1, 4,    '2026-01-16', '2026-06-01', 'Active',  'FP-CS-PC01-A1B2C3',  'Online'),
(2, 1, 2, 3,    '2026-01-20', '2026-05-28', 'Active',  'FP-CS-GPU1-D4E5F6',  'Online'),
(3, 4, 3, 2,    '2026-01-21', '2026-05-30', 'Active',  'FP-EE-WRK1-G7H8I9',  'KeyFile'),
(4, 6, 4, NULL, '2026-03-11', '2026-03-15', 'Revoked', 'FP-ME-PC01-J0K1L2',  'Offline');

-- Audit Log
INSERT INTO AUDIT_LOG (log_id, admin_id, action_type, entity_affected, entity_id, old_value, new_value, timestamp, ip_address) VALUES
(1, 1, 'ADD',      'DEPARTMENT',    1, NULL,     'Computer Science',         '2026-01-10 09:00:00', '192.168.1.100'),
(2, 1, 'ADD',      'LICENSE',       1, NULL,     'MAT-2026-A1B2-C3D4',      '2026-01-14 10:30:00', '192.168.1.100'),
(3, 1, 'ACTIVATE', 'ALLOCATION',    1, NULL,     'MATLAB -> CS (15 seats)',  '2026-01-15 11:00:00', '192.168.1.100'),
(4, 2, 'ADD',      'END_USER',      2, NULL,     'Sara Khan (Student)',      '2026-01-18 14:00:00', '192.168.1.101'),
(5, 1, 'REVOKE',   'LICENSE_USAGE', 4, 'Active', 'Revoked (license expired)','2026-03-15 16:00:00', '192.168.1.100');

-- Notifications
INSERT INTO NOTIFICATION (notif_id, admin_id, license_id, notif_type, message, sent_at, is_read, channel) VALUES
(1, 1, 2,    'ExpiryWarning', 'MATLAB license MAT-2025 expired on 2025-12-01.',       '2025-11-15 08:00:00', 1, 'Email'),
(2, 1, 7,    'ExpiryWarning', 'AutoCAD license ACAD-2024 expired on 2025-06-30.',     '2025-06-01 08:00:00', 1, 'Dashboard'),
(3, 2, 5,    'ExpiryWarning', 'Adobe CC license expiring on 2026-11-30. Renew soon.', '2026-05-30 08:00:00', 0, 'Email'),
(4, 1, NULL, 'SystemAlert',   'Database backup completed successfully.',               '2026-06-01 02:00:00', 0, 'Dashboard');

-- Renewal Requests
INSERT INTO RENEWAL_REQUEST (req_id, license_id, requested_by, requested_date, required_by_date, justification, status, approved_by, approved_date, new_cost_estimate) VALUES
(1, 2, 2, '2025-11-20', '2026-01-01', 'MATLAB license expired. CS dept needs renewal for spring semester.', 'Completed', 1, '2025-11-25', 4500.00),
(2, 7, 1, '2025-06-15', '2025-07-01', 'AutoCAD license for ME dept expired. Requesting renewal.',          'Rejected',  1, '2025-06-20', 4000.00),
(3, 5, 2, '2026-05-30', '2026-11-01', 'Adobe CC nearing expiry. Need for design coursework.',              'Pending',   NULL, NULL,       1375.00);


-- ============================================================================
-- SECTION 3: STORED PROCEDURES
-- ============================================================================

DELIMITER //

-- --------------------------------------------------------------------------
-- SP1: sp_AllocateLicense
-- Purpose: Allocates a license to a department with seat validation.
--          Checks if enough seats are available before allocation.
--          Logs the action in AUDIT_LOG automatically.
-- Parameters:
--   p_license_id   - The license to allocate
--   p_dept_id      - Target department
--   p_admin_id     - Admin performing the allocation
--   p_seats        - Number of seats to allocate
-- --------------------------------------------------------------------------
CREATE PROCEDURE sp_AllocateLicense(
    IN p_license_id  INT,
    IN p_dept_id     INT,
    IN p_admin_id    INT,
    IN p_seats       INT
)
BEGIN
    DECLARE v_seats_allowed  INT;
    DECLARE v_seats_used     INT;
    DECLARE v_seats_available INT;
    DECLARE v_expiry         DATE;
    DECLARE v_alloc_id       INT;
    DECLARE v_software_name  VARCHAR(100);

    -- Get license details
    SELECT l.seats_allowed, l.expiry_date, s.software_name
    INTO v_seats_allowed, v_expiry, v_software_name
    FROM LICENSE l
    INNER JOIN SOFTWARE s ON l.software_id = s.software_id
    WHERE l.license_id = p_license_id;

    -- Calculate seats already used (derived attribute — computed, not stored)
    SELECT COALESCE(SUM(allocated_seats), 0)
    INTO v_seats_used
    FROM ALLOCATION
    WHERE license_id = p_license_id AND status = 'Active';

    SET v_seats_available = v_seats_allowed - v_seats_used;

    -- Validate: enough seats available?
    IF p_seats > v_seats_available THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'ERROR: Not enough seats available for this license.';
    END IF;

    -- Insert the allocation
    INSERT INTO ALLOCATION (license_id, dept_id, allocation_date, allocated_by, allocated_seats, expiry_date, status)
    VALUES (p_license_id, p_dept_id, CURDATE(), p_admin_id, p_seats, v_expiry, 'Active');

    SET v_alloc_id = LAST_INSERT_ID();

    -- Log in AUDIT_LOG
    INSERT INTO AUDIT_LOG (admin_id, action_type, entity_affected, entity_id, old_value, new_value, ip_address)
    VALUES (p_admin_id, 'ACTIVATE', 'ALLOCATION', v_alloc_id, NULL,
            CONCAT(v_software_name, ' -> Dept ', p_dept_id, ' (', p_seats, ' seats)'),
            '127.0.0.1');

    SELECT v_alloc_id AS alloc_id, 'License allocated successfully.' AS message;
END //


-- --------------------------------------------------------------------------
-- SP2: sp_RevokeLicenseAllocation
-- Purpose: Revokes an active allocation and logs the action.
-- Parameters:
--   p_alloc_id  - The allocation to revoke
--   p_admin_id  - Admin performing the revocation
-- --------------------------------------------------------------------------
CREATE PROCEDURE sp_RevokeLicenseAllocation(
    IN p_alloc_id  INT,
    IN p_admin_id  INT
)
BEGIN
    DECLARE v_old_status VARCHAR(20);

    -- Get current status
    SELECT status INTO v_old_status
    FROM ALLOCATION
    WHERE alloc_id = p_alloc_id;

    IF v_old_status IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'ERROR: Allocation not found.';
    END IF;

    IF v_old_status != 'Active' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'ERROR: Only Active allocations can be revoked.';
    END IF;

    -- Revoke the allocation
    UPDATE ALLOCATION
    SET status = 'Revoked'
    WHERE alloc_id = p_alloc_id;

    -- Revoke all related license usage records
    UPDATE LICENSE_USAGE
    SET status = 'Revoked'
    WHERE alloc_id = p_alloc_id AND status = 'Active';

    -- Log in AUDIT_LOG
    INSERT INTO AUDIT_LOG (admin_id, action_type, entity_affected, entity_id, old_value, new_value, ip_address)
    VALUES (p_admin_id, 'REVOKE', 'ALLOCATION', p_alloc_id, 'Active', 'Revoked', '127.0.0.1');

    SELECT 'Allocation revoked successfully.' AS message;
END //


-- --------------------------------------------------------------------------
-- SP3: sp_GetDashboard
-- Purpose: Returns the full allocation dashboard with multi-table JOINs
--          and derived attributes (total_cost, seats_used).
--          Equivalent to the main dashboard query.
-- --------------------------------------------------------------------------
CREATE PROCEDURE sp_GetDashboard()
BEGIN
    SELECT a.alloc_id,
           d.dept_name                       AS department,
           d.dept_code,
           s.software_name                   AS software,
           s.category,
           l.license_key,
           l.expiry_date,
           l.status                          AS license_status,
           a.status                          AS alloc_status,
           a.allocated_seats,
           l.seats_allowed,
           l.license_type,
           v.vendor_name,
           a.allocation_date                 AS allocated_on,
           -- Derived attribute: total cost (computed, NOT stored)
           ROUND(l.seats_allowed * COALESCE(l.cost_per_seat, 0), 2) AS total_cost
    FROM   ALLOCATION  a
    INNER JOIN LICENSE    l ON a.license_id  = l.license_id
    INNER JOIN SOFTWARE   s ON l.software_id = s.software_id
    INNER JOIN DEPARTMENT d ON a.dept_id     = d.dept_id
    LEFT  JOIN VENDOR     v ON l.vendor_id   = v.vendor_id
    ORDER BY a.allocation_date DESC, a.alloc_id DESC;
END //


-- --------------------------------------------------------------------------
-- SP4: sp_GetLicenseDetails
-- Purpose: Returns all license details with derived seats_used column
--          computed via a correlated subquery (NOT stored).
-- --------------------------------------------------------------------------
CREATE PROCEDURE sp_GetLicenseDetails()
BEGIN
    SELECT l.license_id, l.license_key, l.expiry_date, l.status,
           l.license_type, l.seats_allowed, l.purchase_date,
           l.cost_per_seat, l.auto_renew,
           s.software_name, s.category,
           v.vendor_name,
           -- Derived attribute: seats used (computed via subquery, NOT stored)
           COALESCE((SELECT SUM(a.allocated_seats)
                     FROM ALLOCATION a
                     WHERE a.license_id = l.license_id
                       AND a.status = 'Active'), 0) AS seats_used,
           -- Derived attribute: total cost
           ROUND(l.seats_allowed * COALESCE(l.cost_per_seat, 0), 2) AS total_cost
    FROM LICENSE l
    INNER JOIN SOFTWARE s ON l.software_id = s.software_id
    LEFT  JOIN VENDOR v   ON l.vendor_id   = v.vendor_id
    ORDER BY s.software_name, l.license_id;
END //


-- --------------------------------------------------------------------------
-- SP5: sp_SubmitRenewalRequest
-- Purpose: Submits a renewal request for a license and creates
--          a notification for the super admin.
-- Parameters:
--   p_license_id      - License to renew
--   p_admin_id        - Admin submitting the request
--   p_required_by     - Date by which renewal is needed
--   p_justification   - Reason for renewal
--   p_cost_estimate   - Estimated cost of renewal
-- --------------------------------------------------------------------------
CREATE PROCEDURE sp_SubmitRenewalRequest(
    IN p_license_id    INT,
    IN p_admin_id      INT,
    IN p_required_by   DATE,
    IN p_justification TEXT,
    IN p_cost_estimate DECIMAL(10,2)
)
BEGIN
    DECLARE v_req_id INT;
    DECLARE v_license_key VARCHAR(50);

    -- Get license key for the notification message
    SELECT license_key INTO v_license_key
    FROM LICENSE
    WHERE license_id = p_license_id;

    -- Insert the renewal request
    INSERT INTO RENEWAL_REQUEST (license_id, requested_by, required_by_date, justification, new_cost_estimate)
    VALUES (p_license_id, p_admin_id, p_required_by, p_justification, p_cost_estimate);

    SET v_req_id = LAST_INSERT_ID();

    -- Create a notification for the super admin (admin_id = 1)
    INSERT INTO NOTIFICATION (admin_id, license_id, notif_type, message, channel)
    VALUES (1, p_license_id, 'ExpiryWarning',
            CONCAT('Renewal request submitted for license ', v_license_key, '. Review required.'),
            'Dashboard');

    -- Log in AUDIT_LOG
    INSERT INTO AUDIT_LOG (admin_id, action_type, entity_affected, entity_id, old_value, new_value, ip_address)
    VALUES (p_admin_id, 'ADD', 'RENEWAL_REQUEST', v_req_id, NULL,
            CONCAT('Renewal for ', v_license_key), '127.0.0.1');

    SELECT v_req_id AS req_id, 'Renewal request submitted successfully.' AS message;
END //


-- --------------------------------------------------------------------------
-- SP6: sp_ApproveRenewalRequest
-- Purpose: Approves or rejects a renewal request and notifies the requester.
-- Parameters:
--   p_req_id     - The renewal request ID
--   p_admin_id   - Admin approving/rejecting
--   p_decision   - 'Approved' or 'Rejected'
-- --------------------------------------------------------------------------
CREATE PROCEDURE sp_ApproveRenewalRequest(
    IN p_req_id    INT,
    IN p_admin_id  INT,
    IN p_decision  VARCHAR(20)
)
BEGIN
    DECLARE v_requested_by INT;
    DECLARE v_license_id   INT;

    -- Validate decision
    IF p_decision NOT IN ('Approved', 'Rejected') THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'ERROR: Decision must be Approved or Rejected.';
    END IF;

    -- Get request details
    SELECT requested_by, license_id
    INTO v_requested_by, v_license_id
    FROM RENEWAL_REQUEST
    WHERE req_id = p_req_id;

    -- Update the request
    UPDATE RENEWAL_REQUEST
    SET status = p_decision,
        approved_by = p_admin_id,
        approved_date = CURDATE()
    WHERE req_id = p_req_id;

    -- Notify the requester
    INSERT INTO NOTIFICATION (admin_id, license_id, notif_type, message, channel)
    VALUES (v_requested_by, v_license_id, 'SystemAlert',
            CONCAT('Your renewal request #', p_req_id, ' has been ', p_decision, '.'),
            'Dashboard');

    -- Log in AUDIT_LOG
    INSERT INTO AUDIT_LOG (admin_id, action_type, entity_affected, entity_id, old_value, new_value, ip_address)
    VALUES (p_admin_id, 'UPDATE', 'RENEWAL_REQUEST', p_req_id, 'Pending', p_decision, '127.0.0.1');

    SELECT CONCAT('Renewal request ', p_decision, ' successfully.') AS message;
END //


-- --------------------------------------------------------------------------
-- SP7: sp_CheckExpiringLicenses
-- Purpose: Finds all licenses expiring within the next N days and
--          generates notifications for admins who haven't been notified yet.
-- Parameters:
--   p_days - Number of days to look ahead (e.g., 30)
-- --------------------------------------------------------------------------
CREATE PROCEDURE sp_CheckExpiringLicenses(
    IN p_days INT
)
BEGIN
    -- Return expiring licenses with their allocation details
    SELECT l.license_id,
           s.software_name,
           l.license_key,
           l.expiry_date,
           DATEDIFF(l.expiry_date, CURDATE()) AS days_remaining,
           l.seats_allowed,
           v.vendor_name,
           ROUND(l.seats_allowed * COALESCE(l.cost_per_seat, 0), 2) AS renewal_cost
    FROM LICENSE l
    INNER JOIN SOFTWARE s ON l.software_id = s.software_id
    LEFT  JOIN VENDOR v   ON l.vendor_id   = v.vendor_id
    WHERE l.status = 'Active'
      AND l.expiry_date BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL p_days DAY)
    ORDER BY l.expiry_date ASC;
END //


-- --------------------------------------------------------------------------
-- SP8: sp_GetDepartmentReport
-- Purpose: Generates a summary report for a specific department showing
--          all their allocations, users, and hardware.
-- Parameters:
--   p_dept_id - Department to report on
-- --------------------------------------------------------------------------
CREATE PROCEDURE sp_GetDepartmentReport(
    IN p_dept_id INT
)
BEGIN
    -- Department info
    SELECT d.dept_name, d.dept_code, d.dept_head, d.building_name,
           d.floor_no, d.annual_sw_budget, u.name AS university_name
    FROM DEPARTMENT d
    INNER JOIN UNIVERSITY u ON d.university_id = u.university_id
    WHERE d.dept_id = p_dept_id;

    -- Active allocations for this department
    SELECT s.software_name, l.license_key, l.license_type,
           a.allocated_seats, a.allocation_date, a.expiry_date, a.status,
           ROUND(a.allocated_seats * COALESCE(l.cost_per_seat, 0), 2) AS allocation_cost
    FROM ALLOCATION a
    INNER JOIN LICENSE l  ON a.license_id  = l.license_id
    INNER JOIN SOFTWARE s ON l.software_id = s.software_id
    WHERE a.dept_id = p_dept_id
    ORDER BY a.status, s.software_name;

    -- Users in this department
    SELECT full_name, email, designation, employee_id, is_active
    FROM END_USER
    WHERE dept_id = p_dept_id
    ORDER BY full_name;

    -- Hardware in this department
    SELECT hardware_name, hardware_type, model, manufacturer,
           ram_gb, storage_gb, cpu_cores, has_gpu, status
    FROM HARDWARE
    WHERE dept_id = p_dept_id
    ORDER BY hardware_name;
END //


DELIMITER ;


-- ============================================================================
-- SECTION 4: EXAMPLE CALLS TO STORED PROCEDURES
-- ============================================================================

-- Example 1: Allocate MATLAB (license_id=1) to Math dept (dept_id=5),
--            by superadmin (admin_id=1), 8 seats
-- CALL sp_AllocateLicense(1, 5, 1, 8);

-- Example 2: Revoke allocation #8 (Tableau -> BA dept)
-- CALL sp_RevokeLicenseAllocation(8, 1);

-- Example 3: View full dashboard
-- CALL sp_GetDashboard();

-- Example 4: View all license details with computed seats_used
-- CALL sp_GetLicenseDetails();

-- Example 5: Submit a renewal request for Adobe CC (license_id=5)
-- CALL sp_SubmitRenewalRequest(5, 2, '2026-11-01', 'Adobe CC expiring. Need for design courses.', 1375.00);

-- Example 6: Approve renewal request #3
-- CALL sp_ApproveRenewalRequest(3, 1, 'Approved');

-- Example 7: Check licenses expiring in the next 90 days
-- CALL sp_CheckExpiringLicenses(90);

-- Example 8: Generate report for Computer Science department
-- CALL sp_GetDepartmentReport(1);
