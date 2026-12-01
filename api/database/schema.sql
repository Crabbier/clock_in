CREATE TABLE plan_catalog (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    code VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    name VARCHAR(120) NOT NULL,
    max_locations INT UNSIGNED NULL,
    max_active_employees INT UNSIGNED NULL,
    monthly_price_cents BIGINT UNSIGNED NULL,
    currency_code CHAR(3) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'CAD',
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uq_plan_catalog_code (code),
    KEY idx_plan_catalog_active (is_active, name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE organizations (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    name VARCHAR(160) NOT NULL,
    slug VARCHAR(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uq_organizations_slug (slug)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE organization_subscriptions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    plan_id BIGINT UNSIGNED NOT NULL,
    status ENUM('trialing', 'active', 'past_due', 'canceled')
        NOT NULL DEFAULT 'active',
    starts_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    ends_at_utc DATETIME(6) NULL,
    next_payment_due_at_utc DATETIME(6) NULL,
    last_paid_at_utc DATETIME(6) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_organization_subscriptions_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    CONSTRAINT fk_organization_subscriptions_plan
        FOREIGN KEY (plan_id) REFERENCES plan_catalog (id),
    KEY idx_organization_subscriptions_current
        (organization_id, status, starts_at_utc, ends_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO plan_catalog (
    code, name, max_locations, max_active_employees
) VALUES
    ('starter', 'Starter', 1, 20),
    ('team', 'Team', 3, 30);

INSERT INTO organizations (name, slug)
VALUES ('Default organization', 'default');

INSERT INTO organization_subscriptions (organization_id, plan_id, status)
SELECT o.id, p.id, 'active'
FROM organizations AS o
INNER JOIN plan_catalog AS p ON p.code = 'starter'
WHERE o.slug = 'default';

CREATE TABLE locations (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    name VARCHAR(120) NOT NULL,
    address VARCHAR(255) NOT NULL,
    latitude DECIMAL(10,7) NOT NULL,
    longitude DECIMAL(10,7) NOT NULL,
    radius_meters DECIMAL(8,2) NOT NULL DEFAULT 150,
    max_accuracy_meters DECIMAL(8,2) NOT NULL DEFAULT 50,
    timezone VARCHAR(64) NOT NULL DEFAULT 'America/Toronto',
    jurisdiction CHAR(2) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'ON',
    quebec_easter_holiday ENUM('good_friday', 'easter_monday')
        NOT NULL DEFAULT 'good_friday',
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_locations_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    UNIQUE KEY uq_locations_organization_id (organization_id, id),
    KEY idx_locations_active_name (organization_id, is_active, name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employees (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    full_name VARCHAR(160) NOT NULL,
    hired_on DATE NULL,
    pin_lookup_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    pin_hash VARCHAR(255) NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_employees_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    UNIQUE KEY uq_employees_organization_id (organization_id, id),
    UNIQUE KEY uq_employees_pin_lookup_hash (pin_lookup_hash),
    KEY idx_employees_active_name (organization_id, is_active, full_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_locations (
    employee_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NOT NULL,
    assigned_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (employee_id, location_id),
    CONSTRAINT fk_employee_locations_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_employee_locations_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    KEY idx_employee_locations_location (location_id, employee_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE admin_users (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    email VARCHAR(254) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    account_role ENUM('admin', 'manager') NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_admin_users_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    UNIQUE KEY uq_admin_users_organization_id (organization_id, id),
    UNIQUE KEY uq_admin_users_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE admin_locations (
    admin_user_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NOT NULL,
    assigned_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (admin_user_id, location_id),
    CONSTRAINT fk_admin_locations_user
        FOREIGN KEY (admin_user_id) REFERENCES admin_users (id),
    CONSTRAINT fk_admin_locations_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    KEY idx_admin_locations_location (location_id, admin_user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE admin_location_permissions (
    admin_user_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NOT NULL,
    can_manage_employee_details TINYINT(1) NOT NULL DEFAULT 1,
    can_manage_schedules TINYINT(1) NOT NULL DEFAULT 1,
    can_manage_compensation TINYINT(1) NOT NULL DEFAULT 1,
    can_manage_pay_history TINYINT(1) NOT NULL DEFAULT 1,
    can_manage_attendance TINYINT(1) NOT NULL DEFAULT 1,
    can_manage_time_off TINYINT(1) NOT NULL DEFAULT 1,
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (admin_user_id, location_id),
    CONSTRAINT fk_admin_location_permissions_assignment
        FOREIGN KEY (admin_user_id, location_id)
        REFERENCES admin_locations (admin_user_id, location_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE admin_sessions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    admin_user_id BIGINT UNSIGNED NOT NULL,
    token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    expires_at_utc DATETIME(6) NOT NULL,
    last_used_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    revoked_at_utc DATETIME(6) NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_admin_sessions_token_hash (token_hash),
    CONSTRAINT fk_admin_sessions_user
        FOREIGN KEY (admin_user_id) REFERENCES admin_users (id),
    KEY idx_admin_sessions_user_expiry (admin_user_id, expires_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE admin_login_attempts (
    ip_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    window_start_utc DATETIME NOT NULL,
    attempt_count INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (ip_hash, window_start_utc),
    KEY idx_admin_login_attempts_window (window_start_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE developer_users (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    email VARCHAR(254) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uq_developer_users_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE developer_sessions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    developer_user_id BIGINT UNSIGNED NOT NULL,
    token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    expires_at_utc DATETIME(6) NOT NULL,
    last_used_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    revoked_at_utc DATETIME(6) NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_developer_sessions_token_hash (token_hash),
    CONSTRAINT fk_developer_sessions_user
        FOREIGN KEY (developer_user_id) REFERENCES developer_users (id),
    KEY idx_developer_sessions_user_expiry (developer_user_id, expires_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE developer_login_attempts (
    ip_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    window_start_utc DATETIME NOT NULL,
    attempt_count INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (ip_hash, window_start_utc),
    KEY idx_developer_login_attempts_window (window_start_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE organization_invitations (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    admin_user_id BIGINT UNSIGNED NOT NULL,
    email VARCHAR(254) NOT NULL,
    token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    expires_at_utc DATETIME(6) NOT NULL,
    accepted_at_utc DATETIME(6) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uq_organization_invitations_token_hash (token_hash),
    CONSTRAINT fk_organization_invitations_owner
        FOREIGN KEY (organization_id, admin_user_id)
        REFERENCES admin_users (organization_id, id),
    KEY idx_organization_invitations_owner (organization_id, admin_user_id, accepted_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE shifts (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    employee_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NULL,
    clocked_in_at_utc DATETIME(6) NOT NULL,
    clocked_out_at_utc DATETIME(6) NULL,
    clock_in_latitude DECIMAL(10,7) NOT NULL,
    clock_in_longitude DECIMAL(10,7) NOT NULL,
    clock_in_accuracy_meters DECIMAL(8,2) NOT NULL,
    clock_in_distance_meters DECIMAL(10,2) NOT NULL,
    clock_out_latitude DECIMAL(10,7) NULL,
    clock_out_longitude DECIMAL(10,7) NULL,
    clock_out_accuracy_meters DECIMAL(8,2) NULL,
    clock_out_distance_meters DECIMAL(10,2) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_shifts_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_shifts_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    KEY idx_shifts_employee_open (employee_id, clocked_out_at_utc),
    KEY idx_shifts_location_clocked_in (location_id, clocked_in_at_utc),
    KEY idx_shifts_clocked_in (clocked_in_at_utc),
    KEY idx_shifts_clocked_out (clocked_out_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE clock_events (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    shift_id BIGINT UNSIGNED NOT NULL,
    employee_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NULL,
    event_type ENUM('clocked_in', 'clocked_out') NOT NULL,
    occurred_at_utc DATETIME(6) NOT NULL,
    latitude DECIMAL(10,7) NOT NULL,
    longitude DECIMAL(10,7) NOT NULL,
    accuracy_meters DECIMAL(8,2) NOT NULL,
    distance_from_site_meters DECIMAL(10,2) NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_clock_events_shift
        FOREIGN KEY (shift_id) REFERENCES shifts (id),
    CONSTRAINT fk_clock_events_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_clock_events_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    KEY idx_clock_events_employee_time (employee_id, occurred_at_utc),
    KEY idx_clock_events_shift (shift_id),
    KEY idx_clock_events_location_time (location_id, occurred_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE shift_adjustments (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    shift_id BIGINT UNSIGNED NOT NULL,
    admin_user_id BIGINT UNSIGNED NOT NULL,
    reason VARCHAR(500) NOT NULL,
    old_clocked_in_at_utc DATETIME(6) NOT NULL,
    old_clocked_out_at_utc DATETIME(6) NULL,
    new_clocked_in_at_utc DATETIME(6) NOT NULL,
    new_clocked_out_at_utc DATETIME(6) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_shift_adjustments_shift
        FOREIGN KEY (shift_id) REFERENCES shifts (id),
    CONSTRAINT fk_shift_adjustments_admin
        FOREIGN KEY (admin_user_id) REFERENCES admin_users (id),
    KEY idx_shift_adjustments_shift (shift_id, created_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE clock_rate_limits (
    ip_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    window_start_utc DATETIME NOT NULL,
    attempt_count INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (ip_hash, window_start_utc),
    KEY idx_clock_rate_limits_window (window_start_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_portal_accounts (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    employee_id BIGINT UNSIGNED NOT NULL,
    email VARCHAR(254) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    must_change_password TINYINT(1) NOT NULL DEFAULT 1,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uq_employee_portal_accounts_employee (employee_id),
    UNIQUE KEY uq_employee_portal_accounts_email (email),
    CONSTRAINT fk_employee_portal_accounts_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    KEY idx_employee_portal_accounts_active (is_active, email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_sessions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    employee_portal_account_id BIGINT UNSIGNED NOT NULL,
    token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    expires_at_utc DATETIME(6) NOT NULL,
    last_used_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    revoked_at_utc DATETIME(6) NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_employee_sessions_token_hash (token_hash),
    CONSTRAINT fk_employee_sessions_account
        FOREIGN KEY (employee_portal_account_id)
        REFERENCES employee_portal_accounts (id),
    KEY idx_employee_sessions_account_expiry
        (employee_portal_account_id, expires_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_login_attempts (
    ip_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    window_start_utc DATETIME NOT NULL,
    attempt_count INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (ip_hash, window_start_utc),
    KEY idx_employee_login_attempts_window (window_start_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE leave_requests (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    employee_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NOT NULL,
    leave_type ENUM('vacation', 'sick', 'other') NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    start_time TIME NULL,
    end_time TIME NULL,
    timezone VARCHAR(64) NOT NULL DEFAULT 'America/Toronto',
    reason VARCHAR(500) NULL,
    status ENUM('pending', 'approved', 'rejected', 'withdrawn')
        NOT NULL DEFAULT 'pending',
    decision_admin_user_id BIGINT UNSIGNED NULL,
    decision_at_utc DATETIME(6) NULL,
    decision_note VARCHAR(500) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_leave_requests_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_leave_requests_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    CONSTRAINT fk_leave_requests_decision_admin
        FOREIGN KEY (decision_admin_user_id) REFERENCES admin_users (id),
    KEY idx_leave_requests_employee_status
        (employee_id, status, start_date),
    KEY idx_leave_requests_location_status
        (location_id, status, created_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE leave_request_events (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    leave_request_id BIGINT UNSIGNED NOT NULL,
    actor_type ENUM('employee', 'admin', 'system') NOT NULL,
    actor_id BIGINT UNSIGNED NULL,
    event_type ENUM('submitted', 'approved', 'rejected', 'withdrawn') NOT NULL,
    old_status ENUM('pending', 'approved', 'rejected', 'withdrawn') NULL,
    new_status ENUM('pending', 'approved', 'rejected', 'withdrawn') NOT NULL,
    note VARCHAR(500) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_leave_request_events_request
        FOREIGN KEY (leave_request_id) REFERENCES leave_requests (id),
    KEY idx_leave_request_events_request (leave_request_id, created_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_compensation (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    employee_id BIGINT UNSIGNED NOT NULL,
    compensation_type ENUM('hourly', 'annual_salary') NOT NULL,
    gross_amount DECIMAL(12,2) NOT NULL,
    standard_weekly_hours DECIMAL(6,2) NOT NULL,
    vacation_pay_percent DECIMAL(5,2) NOT NULL DEFAULT 4.00,
    holiday_work_option ENUM('legal_default', 'cash_premium', 'substitute_day')
        NOT NULL DEFAULT 'legal_default',
    holiday_option_agreed TINYINT(1) NOT NULL DEFAULT 0,
    agreement_note VARCHAR(500) NULL,
    effective_from DATE NOT NULL,
    effective_to DATE NULL,
    superseded_at_utc DATETIME(6) NULL,
    created_by_admin_user_id BIGINT UNSIGNED NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_employee_compensation_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_employee_compensation_admin
        FOREIGN KEY (created_by_admin_user_id) REFERENCES admin_users (id),
    KEY idx_employee_compensation_current
        (employee_id, effective_from, effective_to)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_schedules (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    employee_id BIGINT UNSIGNED NOT NULL,
    effective_from DATE NOT NULL,
    effective_to DATE NULL,
    superseded_at_utc DATETIME(6) NULL,
    created_by_admin_user_id BIGINT UNSIGNED NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_employee_schedules_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_employee_schedules_admin
        FOREIGN KEY (created_by_admin_user_id) REFERENCES admin_users (id),
    KEY idx_employee_schedules_effective
        (employee_id, effective_from, effective_to)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_schedule_days (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    schedule_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NOT NULL,
    weekday TINYINT UNSIGNED NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    unpaid_break_minutes SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    CONSTRAINT fk_employee_schedule_days_schedule
        FOREIGN KEY (schedule_id) REFERENCES employee_schedules (id),
    CONSTRAINT fk_employee_schedule_days_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    UNIQUE KEY uq_employee_schedule_weekday (schedule_id, weekday),
    KEY idx_employee_schedule_days_location (location_id, weekday)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_special_shifts (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    employee_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NOT NULL,
    shift_date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    unpaid_break_minutes SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    status ENUM('scheduled', 'cancelled') NOT NULL DEFAULT 'scheduled',
    note VARCHAR(255) NULL,
    created_by_admin_user_id BIGINT UNSIGNED NOT NULL,
    cancelled_by_admin_user_id BIGINT UNSIGNED NULL,
    cancelled_at_utc DATETIME(6) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_employee_special_shifts_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_employee_special_shifts_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    CONSTRAINT fk_employee_special_shifts_admin
        FOREIGN KEY (created_by_admin_user_id) REFERENCES admin_users (id),
    CONSTRAINT fk_employee_special_shifts_cancel_admin
        FOREIGN KEY (cancelled_by_admin_user_id) REFERENCES admin_users (id),
    KEY idx_employee_special_shifts_employee_date
        (employee_id, shift_date, status),
    KEY idx_employee_special_shifts_location_date
        (location_id, shift_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_pay_history (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    employee_id BIGINT UNSIGNED NOT NULL,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    regular_wages DECIMAL(12,2) NOT NULL,
    vacation_pay DECIMAL(12,2) NOT NULL DEFAULT 0,
    paid_days DECIMAL(6,2) NOT NULL DEFAULT 0,
    source ENUM('manual', 'csv_import') NOT NULL DEFAULT 'manual',
    reference_note VARCHAR(255) NULL,
    created_by_admin_user_id BIGINT UNSIGNED NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_employee_pay_history_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_employee_pay_history_admin
        FOREIGN KEY (created_by_admin_user_id) REFERENCES admin_users (id),
    UNIQUE KEY uq_employee_pay_history_period (employee_id, period_start, period_end),
    KEY idx_employee_pay_history_period (employee_id, period_end)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
