import { validatePersonalProfile } from '../src/modules/profile/profile-onboarding';
import { ProfileService } from '../src/modules/profile/profile.service';

const valid = { fullName: '  Fictional Member  ', nameLanguage: 'en', birthDate: { calendar: 'AD', value: '2000-02-29' }, fatherName: 'Fictional Parent' };

describe('Self-reported personal profile validation', () => {
  const now = new Date('2026-12-01T18:14:59Z');
  it('preserves the original civil date and trims names without inventing translations', () => {
    expect(validatePersonalProfile(valid, now)).toEqual({ ...valid, fullName: 'Fictional Member' });
    expect(validatePersonalProfile({ ...valid, fullName: 'काल्पनिक सदस्य', nameLanguage: 'ne' }, now).fullName).toBe('काल्पनिक सदस्य');
  });
  it.each([
    {}, null, [], { ...valid, personId: 'not-authority' }, { ...valid, nameLanguage: 'fr' },
    { ...valid, fullName: '' }, { ...valid, fullName: 'X\u0000Y' }, { ...valid, fatherName: 14 },
    ...['2001-02-29', '2000-02-30', '2020-13-01', '2020-01-00', '0000-01-01', '2026-12', '2026-12-02', null].map(value => ({ ...valid, birthDate: { calendar: 'AD', value } })),
    { ...valid, birthDate: { calendar: 'AD', value: '2000-02-29', personId: 'other' } },
  ])('rejects malformed/incomplete/future data: %p', body => {
    expect(() => validatePersonalProfile(body, now)).toThrow();
  });
  it('uses Nepal midnight, allowing today only when that civil date has started in Nepal', () => {
    const body = { ...valid, birthDate: { calendar: 'AD', value: '2026-12-02' } };
    expect(() => validatePersonalProfile(body, now)).toThrow('future');
    expect(validatePersonalProfile(body, new Date('2026-12-01T18:15:00Z')).birthDate.value).toBe('2026-12-02');
  });
  it('does not infer BS conversion from unapproved calendar data', () => {
    expect(() => validatePersonalProfile({ ...valid, birthDate: { calendar: 'BS', value: '2056-01-01' } }, now)).toThrow('awaiting approved calendar data');
  });
});

describe('Personal profile account boundary', () => {
  const userId = '00000000-0000-4000-8000-000000000071';
  function fixture(overrides: any = {}) {
    const user: any = { id: userId, is_active: true, person_id: null, unlinked_profile: { occupation: 'Fictional profession' }, ...overrides };
    const query = jest.fn(async (sql: string, values?: any[]) => {
      if (sql.startsWith('SELECT * FROM user_accounts')) return { rows: [user] };
      if (sql.startsWith('UPDATE user_accounts')) { user.unlinked_profile = JSON.parse(values![0]); return { rows: [] }; }
      return { rows: [] };
    });
    const client = { query };
    const db = { transaction: jest.fn((run: any) => run(client)), query: jest.fn().mockResolvedValue({ rows: [] }) };
    const audit = { recordAuditIntent: jest.fn().mockResolvedValue({}) };
    const userRepo = { findById: jest.fn().mockImplementation(async () => user) };
    const personRepo = { findById: jest.fn(), findNamesByPersonId: jest.fn() };
    const service = new ProfileService(db as any, personRepo as any, {} as any, userRepo as any, audit as any, {} as any);
    return { service, user, query, client, db, audit, personRepo };
  }
  it('durably saves, rehydrates and retries without linking a Person or duplicating audit', async () => {
    const f = fixture();
    const result = await f.service.completePersonalProfile(userId, valid);
    expect(result.personalProfile).toEqual({ ...valid, fullName: 'Fictional Member' });
    expect(result.person.primaryNameEnglish).toBe('Fictional Member');
    expect(result.person.primaryNameNepali).toBe('');
    expect(result.onboarding).toEqual({ required: false, completed: true, familyStatus: 'UNLINKED' });
    expect(f.user.unlinked_profile.occupation).toBe('Fictional profession');
    expect(result.personId).toBeUndefined();
    expect(f.personRepo.findById).not.toHaveBeenCalled();
    expect(f.query.mock.calls[0][0]).toContain('FOR UPDATE');
    expect(f.audit.recordAuditIntent).toHaveBeenCalledWith(expect.objectContaining({
      action: 'PERSONAL_PROFILE_COMPLETED', newValue: { completed: true, sourceCalendar: 'AD' },
    }), f.client);
    expect(JSON.stringify(f.audit.recordAuditIntent.mock.calls)).not.toContain('2000-02-29');
    await f.service.completePersonalProfile(userId, valid);
    expect(f.audit.recordAuditIntent).toHaveBeenCalledTimes(1);
    expect(f.query.mock.calls.filter(([sql]) => sql.startsWith('UPDATE user_accounts'))).toHaveLength(1);
  });
  it('reports required onboarding for untouched accounts, without inventing birth data', async () => {
    const f = fixture();
    const profile = await f.service.getMe(userId);
    expect(profile.onboarding).toEqual({ required: true, completed: false, familyStatus: 'UNLINKED' });
    expect(profile.personalProfile).toBeUndefined();
  });
  it('does not treat a malformed legacy object as completed, and normalizes PostgreSQL JSONB key order', async () => {
    const incomplete = fixture({ unlinked_profile: { personalProfile: {} } });
    expect((await incomplete.service.getMe(userId)).onboarding.completed).toBe(false);
    const profile = { fatherName: 'Fictional Parent', birthDate: { value: '2000-02-29', calendar: 'AD' }, nameLanguage: 'en', fullName: 'Fictional Member' };
    const retained = fixture({ unlinked_profile: { personalProfile: profile } });
    await retained.service.completePersonalProfile(userId, valid);
    expect(retained.audit.recordAuditIntent).not.toHaveBeenCalled();
  });
  it.each([{ person_id: 'canonical-person' }, { is_active: false }, { is_suspended: true }, { deleted_at: new Date() }])('rejects linked or inactive account mutations under the row lock: %p', async overrides => {
    const f = fixture(overrides);
    await expect(f.service.completePersonalProfile(userId, valid)).rejects.toMatchObject({ status: overrides.person_id ? 409 : 403 });
    expect(f.query.mock.calls.some(([sql]) => sql.startsWith('UPDATE'))).toBe(false);
    expect(f.audit.recordAuditIntent).not.toHaveBeenCalled();
  });
  it('does not acknowledge profile completion when durable audit fails', async () => {
    const f = fixture();
    f.audit.recordAuditIntent.mockRejectedValueOnce(new Error('Fictional audit outage'));
    await expect(f.service.completePersonalProfile(userId, valid)).rejects.toThrow('Fictional audit outage');
  });
});
