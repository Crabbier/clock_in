ALTER TABLE organizations
    ADD COLUMN location_verification_required TINYINT(1) NOT NULL DEFAULT 1
        AFTER slug;

ALTER TABLE locations
    ADD COLUMN location_verification_required TINYINT(1) NULL DEFAULT NULL
        AFTER max_accuracy_meters;

ALTER TABLE employees
    ADD COLUMN location_verification_required TINYINT(1) NULL DEFAULT NULL
        AFTER is_active;

ALTER TABLE shifts
    MODIFY clock_in_latitude DECIMAL(10,7) NULL,
    MODIFY clock_in_longitude DECIMAL(10,7) NULL,
    MODIFY clock_in_accuracy_meters DECIMAL(8,2) NULL,
    MODIFY clock_in_distance_meters DECIMAL(10,2) NULL,
    MODIFY clock_out_latitude DECIMAL(10,7) NULL,
    MODIFY clock_out_longitude DECIMAL(10,7) NULL,
    MODIFY clock_out_accuracy_meters DECIMAL(8,2) NULL,
    MODIFY clock_out_distance_meters DECIMAL(10,2) NULL;

ALTER TABLE clock_events
    MODIFY latitude DECIMAL(10,7) NULL,
    MODIFY longitude DECIMAL(10,7) NULL,
    MODIFY accuracy_meters DECIMAL(8,2) NULL,
    MODIFY distance_from_site_meters DECIMAL(10,2) NULL,
    ADD COLUMN validation_method ENUM('geofence', 'assigned_location')
        NOT NULL DEFAULT 'geofence' AFTER event_type;

CREATE TABLE plan_feature_catalog (
    feature_code VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    name VARCHAR(120) NOT NULL,
    PRIMARY KEY (feature_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO plan_feature_catalog (feature_code, name) VALUES
    ('location_verification', 'GPS location verification'),
    ('schedule_calendar', 'Admin schedule calendar'),
    ('daily_gross_estimates', 'Daily gross estimates');

CREATE TABLE plan_feature_entitlements (
    plan_id BIGINT UNSIGNED NOT NULL,
    feature_code VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    is_enabled TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (plan_id, feature_code),
    CONSTRAINT fk_plan_feature_entitlements_plan
        FOREIGN KEY (plan_id) REFERENCES plan_catalog (id),
    CONSTRAINT fk_plan_feature_entitlements_feature
        FOREIGN KEY (feature_code) REFERENCES plan_feature_catalog (feature_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO plan_feature_entitlements (plan_id, feature_code, is_enabled)
SELECT p.id, f.feature_code, 1
FROM plan_catalog AS p
CROSS JOIN plan_feature_catalog AS f;

CREATE TABLE organization_schedule_closures (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    reason VARCHAR(255) NOT NULL,
    created_by_admin_user_id BIGINT UNSIGNED NOT NULL,
    cancelled_by_admin_user_id BIGINT UNSIGNED NULL,
    cancelled_at_utc DATETIME(6) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_schedule_closures_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    CONSTRAINT fk_schedule_closures_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    CONSTRAINT fk_schedule_closures_creator
        FOREIGN KEY (created_by_admin_user_id) REFERENCES admin_users (id),
    CONSTRAINT fk_schedule_closures_canceller
        FOREIGN KEY (cancelled_by_admin_user_id) REFERENCES admin_users (id),
    KEY idx_schedule_closures_dates
        (organization_id, start_date, end_date, cancelled_at_utc),
    KEY idx_schedule_closures_location_dates
        (location_id, start_date, end_date, cancelled_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE employee_schedule_day_offs (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    employee_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NULL,
    shift_date DATE NOT NULL,
    reason VARCHAR(255) NOT NULL,
    created_by_admin_user_id BIGINT UNSIGNED NOT NULL,
    cancelled_by_admin_user_id BIGINT UNSIGNED NULL,
    cancelled_at_utc DATETIME(6) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_schedule_day_offs_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_schedule_day_offs_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    CONSTRAINT fk_schedule_day_offs_creator
        FOREIGN KEY (created_by_admin_user_id) REFERENCES admin_users (id),
    CONSTRAINT fk_schedule_day_offs_canceller
        FOREIGN KEY (cancelled_by_admin_user_id) REFERENCES admin_users (id),
    KEY idx_schedule_day_offs_employee_date
        (employee_id, shift_date, cancelled_at_utc),
    KEY idx_schedule_day_offs_location_date
        (location_id, shift_date, cancelled_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
