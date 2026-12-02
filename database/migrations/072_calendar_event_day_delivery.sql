-- Owner-approved ceremony policy: 08:00 Asia/Kathmandu; calendar push quiet hours 21:00–07:00.
-- BS/Tithi sources remain unconverted and do not acquire an inferred AD occurrence.
ALTER TABLE calendar_notification_recipients ADD COLUMN suppress_push BOOLEAN NOT NULL DEFAULT FALSE;
CREATE TABLE calendar_event_day_reminders (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  event_id UUID NOT NULL REFERENCES calendar_events(id),
  event_version INTEGER NOT NULL,
  recipient_user_id UUID NOT NULL REFERENCES user_accounts(id),
  local_date DATE NOT NULL,
  due_at TIMESTAMPTZ NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'PENDING' CHECK(status IN ('PENDING','EMITTED','CANCELLED','SKIPPED')),
  outbox_id UUID REFERENCES audit_outbox(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(event_id,event_version,recipient_user_id)
);
CREATE INDEX idx_calendar_event_day_due ON calendar_event_day_reminders(due_at,event_id) WHERE status='PENDING';

-- Existing active explicit-AD occurrences also receive the new lifecycle.
-- The worker and dispatcher still reauthorize each saved recipient before use.
INSERT INTO calendar_event_day_reminders(event_id,event_version,recipient_user_id,local_date,due_at)
SELECT e.id,e.version,u.id,(e.starts_at AT TIME ZONE 'Asia/Kathmandu')::date,
  (((e.starts_at AT TIME ZONE 'Asia/Kathmandu')::date+TIME '08:00') AT TIME ZONE 'Asia/Kathmandu')
FROM calendar_events e JOIN user_accounts u ON (u.id=e.host_user_id OR EXISTS(
  SELECT 1 FROM event_invitations i WHERE i.event_id=e.id AND i.invited_user_id=u.id
    AND i.revoked_at IS NULL AND i.rsvp_status<>'DECLINED'))
WHERE e.lifecycle_state='ACTIVE' AND e.starts_at IS NOT NULL AND e.recurrence_rule_id IS NULL
  AND u.is_active=TRUE AND u.is_suspended=FALSE AND u.deleted_at IS NULL
  AND (e.starts_at AT TIME ZONE 'Asia/Kathmandu')::date>=(NOW() AT TIME ZONE 'Asia/Kathmandu')::date
ON CONFLICT DO NOTHING;
