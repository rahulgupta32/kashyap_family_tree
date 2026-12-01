-- Exact-record invitations confer only one verified account-to-Person link.
-- Raw bearer tokens and recipient contact values are never persisted.
CREATE TABLE person_link_invitations (
 id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
 target_person_id uuid NOT NULL REFERENCES persons(id) ON DELETE RESTRICT,
 issuer_user_id uuid NOT NULL REFERENCES user_accounts(id) ON DELETE RESTRICT,
 recipient_channel text NOT NULL CHECK(recipient_channel IN ('EMAIL','PHONE')),
 recipient_hash char(64) NOT NULL,
 token_hash char(64) NOT NULL UNIQUE,
 creation_key uuid NOT NULL,
 payload_hash char(64) NOT NULL,
 reason text NOT NULL CHECK(length(reason) BETWEEN 1 AND 1000),
 created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
 expires_at timestamptz NOT NULL,
 revoked_at timestamptz,
 revoked_by uuid REFERENCES user_accounts(id),
 revocation_reason text,
 consumed_at timestamptz,
 consumed_by uuid REFERENCES user_accounts(id),
 UNIQUE(issuer_user_id,creation_key),
 CHECK(expires_at > created_at),
 CHECK((consumed_at IS NULL) = (consumed_by IS NULL)),
 CHECK((revoked_at IS NULL) = (revoked_by IS NULL)),
 CHECK(consumed_at IS NULL OR revoked_at IS NULL)
);
CREATE INDEX person_link_invitations_person ON person_link_invitations(target_person_id);
