INSERT IGNORE INTO plan_feature_catalog (feature_code, name)
VALUES ('payroll_export', 'Payroll period approval and export');

INSERT IGNORE INTO plan_feature_entitlements (plan_id, feature_code, is_enabled)
SELECT id, 'payroll_export', 1 FROM plan_catalog;

CREATE TABLE organization_pay_schedules (
    organization_id BIGINT UNSIGNED NOT NULL,
    frequency ENUM('weekly', 'biweekly', 'semimonthly', 'monthly') NOT NULL,
    anchor_date DATE NULL,
    pay_day_offset_days TINYINT UNSIGNED NOT NULL DEFAULT 5,
    created_by_admin_user_id BIGINT UNSIGNED NOT NULL,
    updated_by_admin_user_id BIGINT UNSIGNED NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (organization_id),
    CONSTRAINT fk_organization_pay_schedules_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    CONSTRAINT fk_organization_pay_schedules_creator
        FOREIGN KEY (created_by_admin_user_id) REFERENCES admin_users (id),
    CONSTRAINT fk_organization_pay_schedules_updater
        FOREIGN KEY (updated_by_admin_user_id) REFERENCES admin_users (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE organization_pay_schedule_changes (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    admin_user_id BIGINT UNSIGNED NOT NULL,
    reason VARCHAR(500) NOT NULL,
    old_frequency ENUM('weekly', 'biweekly', 'semimonthly', 'monthly') NULL,
    old_anchor_date DATE NULL,
    old_pay_day_offset_days TINYINT UNSIGNED NULL,
    new_frequency ENUM('weekly', 'biweekly', 'semimonthly', 'monthly') NOT NULL,
    new_anchor_date DATE NULL,
    new_pay_day_offset_days TINYINT UNSIGNED NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_pay_schedule_changes_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    CONSTRAINT fk_pay_schedule_changes_admin
        FOREIGN KEY (admin_user_id) REFERENCES admin_users (id),
    KEY idx_pay_schedule_changes_org_time
        (organization_id, created_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE payroll_runs (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    frequency ENUM('weekly', 'biweekly', 'semimonthly', 'monthly') NOT NULL,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    pay_date DATE NOT NULL,
    status ENUM('draft', 'approved', 'locked') NOT NULL DEFAULT 'draft',
    total_gross_estimate DECIMAL(14,2) NOT NULL DEFAULT 0,
    review_required_count INT UNSIGNED NOT NULL DEFAULT 0,
    created_by_admin_user_id BIGINT UNSIGNED NOT NULL,
    approved_by_admin_user_id BIGINT UNSIGNED NULL,
    approved_at_utc DATETIME(6) NULL,
    approval_note VARCHAR(500) NULL,
    locked_by_admin_user_id BIGINT UNSIGNED NULL,
    locked_at_utc DATETIME(6) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_payroll_runs_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    CONSTRAINT fk_payroll_runs_creator
        FOREIGN KEY (created_by_admin_user_id) REFERENCES admin_users (id),
    CONSTRAINT fk_payroll_runs_approver
        FOREIGN KEY (approved_by_admin_user_id) REFERENCES admin_users (id),
    CONSTRAINT fk_payroll_runs_locker
        FOREIGN KEY (locked_by_admin_user_id) REFERENCES admin_users (id),
    UNIQUE KEY uq_payroll_runs_period
        (organization_id, period_start, period_end),
    KEY idx_payroll_runs_org_status (organization_id, status, period_start)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE payroll_run_lines (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    payroll_run_id BIGINT UNSIGNED NOT NULL,
    employee_id BIGINT UNSIGNED NOT NULL,
    employee_name_snapshot VARCHAR(160) NOT NULL,
    line_type ENUM('hourly_shift', 'salary_base', 'attendance_detail') NOT NULL,
    shift_id BIGINT UNSIGNED NULL,
    location_id BIGINT UNSIGNED NULL,
    location_name_snapshot VARCHAR(120) NULL,
    work_date DATE NULL,
    timezone VARCHAR(64) NULL,
    start_time_local VARCHAR(40) NULL,
    end_time_local VARCHAR(40) NULL,
    elapsed_hours DECIMAL(8,2) NULL,
    unpaid_break_minutes DECIMAL(8,2) NULL,
    payable_hours DECIMAL(8,2) NULL,
    compensation_type ENUM('hourly', 'annual_salary') NULL,
    gross_rate DECIMAL(12,4) NULL,
    gross_amount_estimate DECIMAL(14,2) NULL,
    currency_code CHAR(3) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'CAD',
    review_status ENUM('estimated', 'requires_review', 'informational') NOT NULL,
    review_reason VARCHAR(500) NULL,
    details_json LONGTEXT NOT NULL,
    source_shift_updated_at_utc DATETIME(6) NULL,
    source_location_updated_at_utc DATETIME(6) NULL,
    source_breaks_updated_at_utc DATETIME(6) NULL,
    source_compensation_id BIGINT UNSIGNED NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_payroll_run_lines_run
        FOREIGN KEY (payroll_run_id) REFERENCES payroll_runs (id),
    CONSTRAINT fk_payroll_run_lines_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_payroll_run_lines_shift
        FOREIGN KEY (shift_id) REFERENCES shifts (id),
    CONSTRAINT fk_payroll_run_lines_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    CONSTRAINT fk_payroll_run_lines_compensation
        FOREIGN KEY (source_compensation_id) REFERENCES employee_compensation (id),
    KEY idx_payroll_run_lines_run_employee
        (payroll_run_id, employee_id, work_date),
    KEY idx_payroll_run_lines_shift (shift_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE payroll_run_events (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    payroll_run_id BIGINT UNSIGNED NOT NULL,
    admin_user_id BIGINT UNSIGNED NOT NULL,
    event_type ENUM('created', 'refreshed', 'approved', 'locked') NOT NULL,
    reason VARCHAR(500) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_payroll_run_events_run
        FOREIGN KEY (payroll_run_id) REFERENCES payroll_runs (id),
    CONSTRAINT fk_payroll_run_events_admin
        FOREIGN KEY (admin_user_id) REFERENCES admin_users (id),
    KEY idx_payroll_run_events_run_time
        (payroll_run_id, created_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
