DO $$ BEGIN
  IF EXISTS(SELECT 1 FROM calendar_event_day_reminders) THEN
    RAISE EXCEPTION 'CALENDAR_EVENT_DAY_EVIDENCE_RETAINED: use a reviewed forward migration';
  END IF;
END $$;
DROP TABLE calendar_event_day_reminders;
ALTER TABLE calendar_notification_recipients DROP COLUMN suppress_push;
