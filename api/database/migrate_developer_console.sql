ALTER TABLE plan_catalog
    ADD COLUMN monthly_price_cents BIGINT UNSIGNED NULL
        AFTER max_active_employees,
    ADD COLUMN currency_code CHAR(3) CHARACTER SET ascii COLLATE ascii_bin
        NOT NULL DEFAULT 'CAD' AFTER monthly_price_cents;

ALTER TABLE organization_subscriptions
    ADD COLUMN next_payment_due_at_utc DATETIME(6) NULL AFTER ends_at_utc,
    ADD COLUMN last_paid_at_utc DATETIME(6) NULL AFTER next_payment_due_at_utc;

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
