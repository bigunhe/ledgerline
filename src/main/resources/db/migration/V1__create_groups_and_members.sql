CREATE TABLE expense_groups (
                                id                UUID         PRIMARY KEY,
                                name              VARCHAR(80)  NOT NULL CHECK (length(trim(name)) > 0),
                                currency          CHAR(3)      NOT NULL DEFAULT 'LKR' CHECK (currency = 'LKR'),
                                invite_token_hash BYTEA        NOT NULL UNIQUE CHECK (octet_length(invite_token_hash) = 32),
                                view_token_hash   BYTEA        NOT NULL UNIQUE CHECK (octet_length(view_token_hash) = 32),
                                created_at        TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE members (
                         id           UUID        PRIMARY KEY,
                         group_id     UUID        NOT NULL REFERENCES expense_groups (id),
                         display_name VARCHAR(40) NOT NULL CHECK (length(trim(display_name)) > 0),
                         is_creator   BOOLEAN     NOT NULL DEFAULT false,
                         created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX uq_members_group_name  ON members (group_id, lower(display_name));
CREATE UNIQUE INDEX uq_members_one_creator ON members (group_id) WHERE is_creator;

CREATE TABLE devices (
                         id           UUID        PRIMARY KEY,
                         member_id    UUID        NOT NULL REFERENCES members (id),
                         token_hash   BYTEA       NOT NULL UNIQUE CHECK (octet_length(token_hash) = 32),
                         created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
                         last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_devices_member ON devices (member_id);

CREATE TABLE join_requests (
                               id                UUID        PRIMARY KEY,
                               group_id          UUID        NOT NULL REFERENCES expense_groups (id),
                               requested_name    VARCHAR(40),
                               member_id         UUID        REFERENCES members (id),
                               device_token_hash BYTEA       NOT NULL UNIQUE CHECK (octet_length(device_token_hash) = 32),
                               status            VARCHAR(10) NOT NULL DEFAULT 'PENDING'
                                   CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
                               decided_by        UUID        REFERENCES members (id),
                               decided_at        TIMESTAMPTZ,
                               created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
                               CHECK ((requested_name IS NULL) <> (member_id IS NULL)),
                               CHECK ((status = 'PENDING') = (decided_by IS NULL AND decided_at IS NULL))
);
CREATE INDEX idx_join_requests_group_status ON join_requests (group_id, status);