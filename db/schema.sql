CREATE TABLE areas (
    id              SERIAL PRIMARY KEY,
    name            VARCHAR(50)  NOT NULL UNIQUE
);
CREATE TABLE households (
    id              SERIAL PRIMARY KEY,
    id_number  VARCHAR(20)  NOT NULL UNIQUE,
    name       VARCHAR(100) NOT NULL,
    area_id         INT          NOT NULL REFERENCES areas(id) ON DELETE RESTRICT,
    password_hash   VARCHAR(255) NOT NULL,
    member_count    INT          NOT NULL DEFAULT 1 CHECK (member_count > 0), --It need to be modified to be compatible with the members
    status          VARCHAR(12)  NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'verified', 'unverified'))
);
CREATE TABLE members (  
    id              SERIAL PRIMARY KEY,
    id_number       VARCHAR(20)  NOT NULL UNIQUE,
    household_id    INT          REFERENCES households(id) ON DELETE CASCADE,
    name            VARCHAR(100) NOT NULL,
    birth_date      DATE         NOT NULL,
    gender          VARCHAR(10)  NOT NULL CHECK (gender IN ('male', 'female')),
    relationship    VARCHAR(50)  NOT NULL check (relationship IN ('head', 'spouse', 'child', 'parent', 'sibling', 'other'))
);
CREATE TABLE givers (
    id              SERIAL PRIMARY KEY,
    name            VARCHAR(100) NOT NULL,
    username        VARCHAR(50)  NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,
    role            VARCHAR(20)  NOT NULL CHECK (role IN ('org', 'volunteer')),
    can_manage_households BOOLEAN      NOT NULL DEFAULT FALSE,
    can_manage_aid_types BOOLEAN      NOT NULL DEFAULT FALSE,
    description     TEXT
);
CREATE TABLE aid_types (
    id              SERIAL PRIMARY KEY,
    name            VARCHAR(100) NOT NULL UNIQUE,
    description     TEXT,
    --The min_days_between column is used to enforce a minimum number of days between aid distributions for the same household. This is important to prevent abuse of the aid system and ensure fair distribution among households.
    min_days_between INT         NOT NULL CHECK (min_days_between >= 0)
);
CREATE TABLE aid_logs (
    id              SERIAL PRIMARY KEY,
    household_id    INT          NOT NULL REFERENCES households(id) ON DELETE CASCADE,
    aid_type_id     INT          NOT NULL REFERENCES aid_types(id) ON DELETE CASCADE,
    distribution_date DATE       NOT NULL DEFAULT NOW(),
    quantity        INT          NOT NULL CHECK (quantity > 0),
    given_by       INT          NOT NULL REFERENCES givers(id),
    objected_by_household     BOOLEAN      NOT NULL DEFAULT FALSE,
    household_objection_reason TEXT,
    override_reason  TEXT,
    UNIQUE (household_id, aid_type_id, distribution_date)
);
