import { ChatCallsService } from '../src/modules/chat/chat-calls.service';
import { directParticipantsEligible } from '../src/modules/chat/direct-chat-safety';

jest.mock('../src/modules/chat/direct-chat-safety', () => ({
  directParticipantsEligible: jest.fn().mockResolvedValue(true),
}));

describe('Chat call signaling controls', () => {
  const user = { id: 'member' } as any;
  const id = 'e47d9af9-71d9-4913-92d1-890cf04ed380';
  const env = process.env;
  beforeEach(() => {
    process.env = { ...env, CHAT_CALLS_ENABLED: 'true' };
    (directParticipantsEligible as jest.Mock).mockResolvedValue(true);
  });
  afterEach(() => { process.env = env; });

  it('checks the feature flag and action before touching the database', async () => {
    const db = { transaction: jest.fn() };
    const calls = new ChatCallsService(db as any, {} as any);
    delete process.env.CHAT_CALLS_ENABLED;
    await expect(calls.manage(id, user)).rejects.toThrow('Calls unavailable');
    process.env.CHAT_CALLS_ENABLED = 'true';
    await expect(calls.manage(id, user, { action: 'VIEW' })).rejects.toThrow('Invalid call action');
    expect(db.transaction).not.toHaveBeenCalled();
  });

  it('checks direct-chat blocks before creating a call', async () => {
    const query = jest.fn().mockResolvedValueOnce({ rows: [] }).mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ blocked: true }] });
    const db = { transaction: (work: Function) => work({ query }) };
    const chat = { lockForCallReconciliation: jest.fn().mockResolvedValue({ conversation_type: 'DIRECT' }) };
    const calls = new ChatCallsService(db as any, chat as any);
    await expect(calls.manage(id, user, { action: 'START', media: 'VOICE' })).rejects.toThrow('Calling is blocked');
    expect(chat.lockForCallReconciliation).toHaveBeenCalledWith(id, user, { query });
    expect(query.mock.calls.some(([sql]) => sql.includes('INSERT INTO chat_calls'))).toBe(false);
  });

  it('persists a ringing direct call and joins the caller atomically', async () => {
    const ringUntil = new Date();
    const query = jest.fn(async (sql: string) => ({
      rows: sql.includes('INSERT INTO chat_calls')
        ? [{ id, caller_id: user.id, media: 'VIDEO', state: 'RINGING', ring_until: ringUntil }]
        : sql.includes('ORDER BY user_id') ? [{ user_id: user.id }] : [],
    }));
    const db = { transaction: (work: Function) => work({ query }) };
    const chat = { lockForCallReconciliation: jest.fn().mockResolvedValue({ conversation_type: 'DIRECT' }) };
    const calls = new ChatCallsService(db as any, chat as any);
    await expect(calls.manage(id, user, { action: 'START', media: 'VIDEO' })).resolves.toEqual({
      call: { id, media: 'VIDEO', state: 'RINGING', startedByMe: true, ringUntil, joined: true, participantCount: 1 },
    });
    expect(query.mock.calls.some(([sql]) => sql.includes('INSERT INTO chat_call_participants'))).toBe(true);
  });

  it('revokes an ineligible participant before deleting reconciliation state', async () => {
    const staleUser = '7375cb6f-d20f-4998-8d85-0a6486102405';
    const operations: string[] = [];
    const query = jest.fn(async (sql: string) => {
      if (sql.includes('SELECT DISTINCT p.user_id')) return { rows: [{ user_id: staleUser }] };
      if (sql.includes('DELETE FROM chat_call_participants')) operations.push('delete');
      return { rows: [] };
    });
    const client = { query };
    const media = { revoke: jest.fn(async () => { operations.push('revoke'); }) };
    const calls = new ChatCallsService({ transaction: (work: Function) => work(client) } as any,
      { lockForCallReconciliation: jest.fn().mockResolvedValue({ conversation_type: 'GROUP' }) } as any, media as any);
    await expect(calls.manage(id, user)).resolves.toEqual({ call: null });
    expect(media.revoke).toHaveBeenCalledWith(client, id, staleUser);
    expect(operations).toEqual(['revoke', 'delete']);
  });

  it('retains reconciliation state when provider removal fails', async () => {
    const query = jest.fn(async (_sql: string) => ({ rows: [{ user_id: 'stale-user' }] }));
    const media = { revoke: jest.fn().mockRejectedValue(new Error('Provider unavailable')) };
    const calls = new ChatCallsService({ transaction: (work: Function) => work({ query }) } as any,
      { lockForCallReconciliation: jest.fn().mockResolvedValue({ conversation_type: 'GROUP' }) } as any, media as any);
    await expect(calls.manage(id, user)).rejects.toThrow('Provider unavailable');
    expect(query).toHaveBeenCalledTimes(1);
    expect(query.mock.calls[0][0]).not.toContain('DELETE');
  });

  it('commits direct cleanup before denying an ineligible conversation without issuing credentials', async () => {
    (directParticipantsEligible as jest.Mock).mockResolvedValue(false);
    const operations: string[] = [];
    const query = jest.fn(async (sql: string) => {
      if (sql.includes('DELETE FROM chat_call_participants')) operations.push('delete');
      return { rows: [] };
    });
    const client = { query };
    const db = { transaction: async (work: Function) => {
      const result = await work(client); operations.push('commit'); return result;
    } };
    const media = { revoke: jest.fn(async () => { operations.push('revoke'); }), credential: jest.fn() };
    const calls = new ChatCallsService(db as any,
      { lockForCallReconciliation: jest.fn().mockResolvedValue({ conversation_type: 'DIRECT' }) } as any, media as any);
    await expect(calls.manage(id, user, { action: 'MEDIA', callId: id })).rejects.toThrow('Direct conversation is unavailable');
    expect(operations).toEqual(['revoke', 'delete', 'commit']);
    expect(media.credential).not.toHaveBeenCalled();
  });

  it('does not reconcile or revoke when the caller is not a current authorized member', async () => {
    const query = jest.fn();
    const media = { revoke: jest.fn() };
    const calls = new ChatCallsService({ transaction: (work: Function) => work({ query }) } as any,
      { lockForCallReconciliation: jest.fn().mockRejectedValue(new Error('Conversation not found')) } as any, media as any);
    await expect(calls.manage(id, user)).rejects.toThrow('Conversation not found');
    expect(query).not.toHaveBeenCalled();
    expect(media.revoke).not.toHaveBeenCalled();
  });
});
