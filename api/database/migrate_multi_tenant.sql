CREATE TABLE plan_catalog (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    code VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    name VARCHAR(120) NOT NULL,
    max_locations INT UNSIGNED NULL,
    max_active_employees INT UNSIGNED NULL,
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
    ('team', 'Team', 3, 30),
    ('legacy', 'Legacy', NULL, NULL);

INSERT INTO organizations (name, slug)
VALUES ('Default organization', 'default');

ALTER TABLE locations
    ADD COLUMN organization_id BIGINT UNSIGNED NULL;
ALTER TABLE employees
    ADD COLUMN organization_id BIGINT UNSIGNED NULL;
ALTER TABLE admin_users
    ADD COLUMN organization_id BIGINT UNSIGNED NULL;

UPDATE locations
SET organization_id = (SELECT id FROM organizations WHERE slug = 'default');
UPDATE employees
SET organization_id = (SELECT id FROM organizations WHERE slug = 'default');
UPDATE admin_users
SET organization_id = (SELECT id FROM organizations WHERE slug = 'default');

ALTER TABLE locations
    MODIFY organization_id BIGINT UNSIGNED NOT NULL,
    DROP INDEX idx_locations_active_name,
    ADD CONSTRAINT fk_locations_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    ADD UNIQUE KEY uq_locations_organization_id (organization_id, id),
    ADD KEY idx_locations_active_name (organization_id, is_active, name);

ALTER TABLE employees
    MODIFY organization_id BIGINT UNSIGNED NOT NULL,
    DROP INDEX idx_employees_active_name,
    ADD CONSTRAINT fk_employees_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    ADD UNIQUE KEY uq_employees_organization_id (organization_id, id),
    ADD KEY idx_employees_active_name (organization_id, is_active, full_name);

ALTER TABLE admin_users
    MODIFY organization_id BIGINT UNSIGNED NOT NULL,
    ADD CONSTRAINT fk_admin_users_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (id),
    ADD UNIQUE KEY uq_admin_users_organization_id (organization_id, id);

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

INSERT INTO admin_location_permissions (admin_user_id, location_id)
SELECT admin_user_id, location_id FROM admin_locations;

INSERT INTO organization_subscriptions (organization_id, plan_id, status)
SELECT o.id, p.id, 'active'
FROM organizations AS o
INNER JOIN plan_catalog AS p ON p.code = 'legacy'
WHERE o.slug = 'default';
