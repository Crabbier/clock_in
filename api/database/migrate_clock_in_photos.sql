INSERT IGNORE INTO plan_feature_catalog (feature_code, name)
VALUES ('clock_in_photos', 'Clock-in photo verification');

INSERT IGNORE INTO plan_feature_entitlements (plan_id, feature_code, is_enabled)
SELECT id, 'clock_in_photos', 0 FROM plan_catalog;

ALTER TABLE organizations
    ADD COLUMN clock_in_photo_required TINYINT(1) NOT NULL DEFAULT 0
        AFTER location_verification_required;

ALTER TABLE locations
    ADD COLUMN clock_in_photo_required TINYINT(1) NULL DEFAULT NULL
        AFTER location_verification_required;

CREATE TABLE shift_clock_in_photos (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    shift_id BIGINT UNSIGNED NOT NULL,
    employee_id BIGINT UNSIGNED NOT NULL,
    location_id BIGINT UNSIGNED NOT NULL,
    storage_key VARCHAR(255) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    mime_type VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    file_size_bytes INT UNSIGNED NOT NULL,
    consented_at_utc DATETIME(6) NOT NULL,
    captured_at_utc DATETIME(6) NOT NULL,
    expires_at_utc DATETIME(6) NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    UNIQUE KEY uq_shift_clock_in_photos_shift (shift_id),
    UNIQUE KEY uq_shift_clock_in_photos_storage_key (storage_key),
    CONSTRAINT fk_shift_clock_in_photos_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    CONSTRAINT fk_shift_clock_in_photos_shift
        FOREIGN KEY (shift_id) REFERENCES shifts (id),
    CONSTRAINT fk_shift_clock_in_photos_employee
        FOREIGN KEY (employee_id) REFERENCES employees (id),
    CONSTRAINT fk_shift_clock_in_photos_location
        FOREIGN KEY (location_id) REFERENCES locations (id),
    KEY idx_shift_clock_in_photos_expiry (expires_at_utc),
    KEY idx_shift_clock_in_photos_location_time
        (organization_id, location_id, captured_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE shift_clock_in_photo_access_events (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id BIGINT UNSIGNED NOT NULL,
    shift_id BIGINT UNSIGNED NOT NULL,
    admin_user_id BIGINT UNSIGNED NOT NULL,
    accessed_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_shift_clock_in_photo_access_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    CONSTRAINT fk_shift_clock_in_photo_access_shift
        FOREIGN KEY (shift_id) REFERENCES shifts (id),
    CONSTRAINT fk_shift_clock_in_photo_access_admin
        FOREIGN KEY (admin_user_id) REFERENCES admin_users (id),
    KEY idx_shift_clock_in_photo_access_shift
        (organization_id, shift_id, accessed_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
