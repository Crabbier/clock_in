CREATE TABLE IF NOT EXISTS employee_portal_accounts (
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

CREATE TABLE IF NOT EXISTS employee_sessions (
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

CREATE TABLE IF NOT EXISTS employee_login_attempts (
    ip_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    window_start_utc DATETIME NOT NULL,
    attempt_count INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (ip_hash, window_start_utc),
    KEY idx_employee_login_attempts_window (window_start_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS leave_requests (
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

CREATE TABLE IF NOT EXISTS leave_request_events (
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
