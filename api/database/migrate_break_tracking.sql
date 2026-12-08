ALTER TABLE shifts
    ADD COLUMN break_tracking_complete TINYINT(1) NOT NULL DEFAULT 0
        AFTER clocked_out_at_utc;

CREATE TABLE shift_breaks (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    shift_id BIGINT UNSIGNED NOT NULL,
    started_at_utc DATETIME(6) NOT NULL,
    ended_at_utc DATETIME(6) NULL,
    payment_classification ENUM('unclassified', 'paid', 'unpaid')
        NOT NULL DEFAULT 'unclassified',
    classification_note VARCHAR(500) NULL,
    recorded_by_admin_user_id BIGINT UNSIGNED NULL,
    classified_by_admin_user_id BIGINT UNSIGNED NULL,
    classified_at_utc DATETIME(6) NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
        ON UPDATE CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_shift_breaks_shift
        FOREIGN KEY (shift_id) REFERENCES shifts (id),
    CONSTRAINT fk_shift_breaks_recorder
        FOREIGN KEY (recorded_by_admin_user_id) REFERENCES admin_users (id),
    CONSTRAINT fk_shift_breaks_classifier
        FOREIGN KEY (classified_by_admin_user_id) REFERENCES admin_users (id),
    KEY idx_shift_breaks_shift_started (shift_id, started_at_utc),
    KEY idx_shift_breaks_open (shift_id, ended_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE shift_break_adjustments (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    shift_break_id BIGINT UNSIGNED NOT NULL,
    admin_user_id BIGINT UNSIGNED NOT NULL,
    action ENUM('created', 'updated') NOT NULL,
    reason VARCHAR(500) NOT NULL,
    old_started_at_utc DATETIME(6) NULL,
    old_ended_at_utc DATETIME(6) NULL,
    old_payment_classification ENUM('unclassified', 'paid', 'unpaid') NULL,
    new_started_at_utc DATETIME(6) NOT NULL,
    new_ended_at_utc DATETIME(6) NULL,
    new_payment_classification ENUM('unclassified', 'paid', 'unpaid') NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_shift_break_adjustments_break
        FOREIGN KEY (shift_break_id) REFERENCES shift_breaks (id),
    CONSTRAINT fk_shift_break_adjustments_admin
        FOREIGN KEY (admin_user_id) REFERENCES admin_users (id),
    KEY idx_shift_break_adjustments_break
        (shift_break_id, created_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE shift_break_tracking_adjustments (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    shift_id BIGINT UNSIGNED NOT NULL,
    admin_user_id BIGINT UNSIGNED NOT NULL,
    reason VARCHAR(500) NOT NULL,
    old_break_tracking_complete TINYINT(1) NOT NULL,
    new_break_tracking_complete TINYINT(1) NOT NULL,
    created_at_utc DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (id),
    CONSTRAINT fk_shift_break_tracking_adjustments_shift
        FOREIGN KEY (shift_id) REFERENCES shifts (id),
    CONSTRAINT fk_shift_break_tracking_adjustments_admin
        FOREIGN KEY (admin_user_id) REFERENCES admin_users (id),
    KEY idx_shift_break_tracking_adjustments_shift
        (shift_id, created_at_utc)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE clock_events
    MODIFY event_type ENUM(
        'clocked_in', 'clocked_out', 'break_started', 'break_ended'
    ) NOT NULL,
    MODIFY validation_method ENUM(
        'geofence', 'assigned_location', 'not_checked'
    ) NOT NULL DEFAULT 'geofence',
    ADD COLUMN shift_break_id BIGINT UNSIGNED NULL AFTER shift_id,
    ADD KEY idx_clock_events_break (shift_break_id),
    ADD CONSTRAINT fk_clock_events_break
        FOREIGN KEY (shift_break_id) REFERENCES shift_breaks (id);
