ALTER TABLE user_accounts
  ALTER COLUMN privacy_settings SET DEFAULT '{"profileVisibility":"PRIVATE","contactVisibility":"PRIVATE","addressVisibility":"PRIVATE","dobVisibility":"PRIVATE"}'::jsonb;
