ALTER TABLE locations
    ADD COLUMN jurisdiction CHAR(2) CHARACTER SET ascii COLLATE ascii_bin
        NOT NULL DEFAULT 'ON' AFTER timezone,
    ADD COLUMN quebec_easter_holiday ENUM('good_friday', 'easter_monday')
        NOT NULL DEFAULT 'good_friday' AFTER jurisdiction;

ALTER TABLE employees
    ADD COLUMN hired_on DATE NULL AFTER full_name;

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
