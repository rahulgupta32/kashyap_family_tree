-- Preserve redemption evidence; application rollback must not erase identity history.
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM person_link_invitations) THEN
  RAISE EXCEPTION 'Retain person invitation evidence; use a reviewed forward-fix';
 END IF;
END $$;
DROP TABLE person_link_invitations;
