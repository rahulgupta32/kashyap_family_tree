ALTER TABLE user_accounts
  ALTER COLUMN privacy_settings SET DEFAULT '{"profileVisibility":"VERIFIED_COMMUNITY","contactVisibility":"IMMEDIATE_FAMILY","addressVisibility":"IMMEDIATE_FAMILY"}'::jsonb;
