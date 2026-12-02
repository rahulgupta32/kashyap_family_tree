const NEPAL_OFFSET_MS=345*60*1000;

/** Owner-approved fixed Nepal policy. Does not convert BS/Tithi source values. */
export function calendarPushResumeAt(now:Date):Date|null{
  const local=new Date(now.getTime()+NEPAL_OFFSET_MS);
  const hour=local.getUTCHours();
  if(hour>=7&&hour<21)return null;
  const day=local.getUTCDate()+(hour>=21?1:0);
  return new Date(Date.UTC(local.getUTCFullYear(),local.getUTCMonth(),day,7)-NEPAL_OFFSET_MS);
}
