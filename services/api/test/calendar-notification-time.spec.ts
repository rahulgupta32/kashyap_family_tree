import {calendarPushResumeAt} from '../src/modules/calendar/calendar-notification-time';

describe('Approved calendar PUSH quiet hours in Asia/Kathmandu',()=>{
  it.each([
    ['2026-12-01T01:14:59Z','2026-12-01T01:15:00.000Z'], // 06:59:59 → 07:00 NPT
    ['2026-12-01T01:15:00Z',null],
    ['2026-12-01T02:15:00Z',null], // 08:00 is outside quiet hours
    ['2026-12-01T15:14:59Z',null], // 20:59:59 NPT
    ['2026-12-01T15:15:00Z','2026-12-02T01:15:00.000Z'], // 21:00 NPT
    ['2026-12-31T18:15:00Z','2027-01-01T01:15:00.000Z'], // Nepal midnight/year boundary
    ['2028-02-29T17:30:00Z','2028-03-01T01:15:00.000Z'],
  ])('defers %s until %s',(instant,resume)=>{
    expect(calendarPushResumeAt(new Date(instant))?.toISOString()??null).toBe(resume);
  });
  it.each(['UTC','America/New_York','Asia/Kathmandu'])('does not inherit host DST or zone %s',zone=>{
    const prior=process.env.TZ;
    try{process.env.TZ=zone;expect(calendarPushResumeAt(new Date('2026-03-08T17:00:00Z'))?.toISOString()).toBe('2026-03-09T01:15:00.000Z');}
    finally{if(prior===undefined)delete process.env.TZ;else process.env.TZ=prior;}
  });
});
