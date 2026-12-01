'use client';

import { useRef, useState } from 'react';
import type { FormEvent } from 'react';
import type { IssuePersonInvitationDto, PersonInvitationReceiptDto } from '@kashyap/contracts';
import { ApiClient, SessionRefreshError } from '../lib/api-client';

const field = 'block w-full rounded-lg border border-slate-300 px-3 py-2 text-sm';
const button = 'rounded-lg border border-slate-300 px-3 py-2 text-sm font-semibold disabled:opacity-50';

export function PersonInvitationPanel({ personId, accessToken }: { personId: string; accessToken: string }) {
  const [open, setOpen] = useState(false);
  const [channel, setChannel] = useState<'EMAIL' | 'PHONE'>('EMAIL');
  const [receipt, setReceipt] = useState<PersonInvitationReceiptDto | null>(null);
  const [busy, setBusy] = useState(false);
  const [issueUnconfirmed, setIssueUnconfirmed] = useState(false);
  const [pendingList, setPendingList] = useState<PersonInvitationReceiptDto[] | null>(null);
  const [error, setError] = useState('');
  const pendingIssue = useRef<IssuePersonInvitationDto | null>(null);
  const inFlight = useRef(false);

  async function issue(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (inFlight.current) return;
    const data = new FormData(event.currentTarget);
    const draft = pendingIssue.current ?? {
      creationKey: crypto.randomUUID(), personId,
      recipient: { channel, value: String(data.get('recipient') || '').trim() },
      expiresInHours: Number(data.get('expiry')),
      reason: String(data.get('reason') || '').trim(),
    };
    pendingIssue.current = draft;
    inFlight.current = true;
    setBusy(true);
    setError('');
    try {
      const result = await ApiClient.issuePersonInvitation(draft, accessToken);
      if (typeof result.id !== 'string' || !result.id || !['PENDING', 'REVOKED', 'EXPIRED', 'REDEEMED'].includes(result.status) ||
          !Number.isFinite(Date.parse(result.expiresAt)) || (result.token !== undefined && !/^[A-Za-z0-9_-]{43}$/.test(result.token))) {
        throw new Error('Invalid invitation response');
      }
      pendingIssue.current = null;
      setIssueUnconfirmed(false);
      setReceipt(result);
    } catch (cause) {
      if (cause instanceof SessionRefreshError && [400, 401, 403, 404].includes(cause.status)) {
        pendingIssue.current = null;
        setIssueUnconfirmed(false);
        setError('The invitation was refused. Check the recipient details and your review authority.');
      } else {
        setIssueUnconfirmed(true);
        setError('Issuance could not be confirmed. Retry the same request to check its outcome.');
      }
    } finally {
      inFlight.current = false;
      setBusy(false);
    }
  }

  async function showPending() {
    if (inFlight.current) return;
    inFlight.current = true;
    setOpen(true);
    setPendingList([]);
    setBusy(true);
    setError('');
    try {
      setPendingList(await ApiClient.listPendingPersonInvitations(personId, accessToken));
    } catch {
      setPendingList([]);
      setError('Pending invitations could not be loaded. Close the panel and try again.');
    } finally {
      inFlight.current = false;
      setBusy(false);
    }
  }

  async function revoke(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!receipt || inFlight.current) return;
    const reason = String(new FormData(event.currentTarget).get('reason') || '').trim();
    inFlight.current = true;
    setBusy(true);
    setError('');
    try {
      const result = await ApiClient.revokePersonInvitation(receipt.id, reason, accessToken);
      if (result.id !== receipt.id || result.revoked !== true) throw new Error('Invalid revocation response');
      setReceipt({ ...receipt, status: 'REVOKED', token: undefined });
    } catch {
      setError('Revocation could not be confirmed. Check the invitation or retry.');
    } finally {
      inFlight.current = false;
      setBusy(false);
    }
  }

  function close() {
    if (inFlight.current) return;
    setOpen(false);
    setReceipt(null);
    setPendingList(null);
    setIssueUnconfirmed(false);
    pendingIssue.current = null;
    setError('');
    setChannel('EMAIL');
  }

  return <section aria-labelledby="person-invitation-title" className="space-y-3 rounded-xl border border-slate-200 bg-white p-5">
    <h3 id="person-invitation-title" className="font-bold text-slate-900">परिवारको निमन्त्रणा · Family invitation</h3>
    {!open ? <div className="flex flex-wrap gap-2">
      <button type="button" className={button} onClick={() => setOpen(true)}>Create invitation</button>
      <button type="button" className={button} onClick={showPending}>Pending invitations</button>
    </div> : <>
      {receipt ? <div className="space-y-3">
        <p role="status">{receipt.status === 'PENDING' ? 'Invitation created.' : `Invitation status: ${receipt.status.toLowerCase()}.`}</p>
        <p className="text-sm">Expires {new Date(receipt.expiresAt).toLocaleString()}</p>
        {receipt.status === 'PENDING' && (receipt.token ? <>
          <label className="block text-sm">Invitation code<input className={field} readOnly value={receipt.token} autoComplete="off" spellCheck={false} /></label>
          <p className="text-sm">This code is shown once. Share it privately with the intended recipient, who can enter it in My Profile.</p>
        </> : <p className="text-sm">The code was already issued. Revoke this invitation and create a new one if the recipient needs a code.</p>)}
        {receipt.status === 'PENDING' && <form onSubmit={revoke} className="space-y-2">
          <label className="block text-sm">Revocation reason<input name="reason" className={field} required maxLength={1000} disabled={busy} /></label>
          <button type="submit" className={button} disabled={busy}>Revoke invitation</button>
        </form>}
      </div> : pendingList !== null ? <ul className="space-y-2 text-sm">
        {busy && <li role="status">Loading pending invitations…</li>}
        {!busy && pendingList.length === 0 && !error && <li>You have no pending invitations for this person.</li>}
        {pendingList.map(item => <li key={item.id} className="flex flex-wrap items-center gap-2">
          <span>Expires {new Date(item.expiresAt).toLocaleString()}</span>
          <button type="button" className={button} onClick={() => setReceipt(item)}>Manage invitation {item.id.slice(0, 8)}</button>
        </li>)}
      </ul> : <form onSubmit={issue} className="space-y-3">
        <fieldset disabled={busy || issueUnconfirmed} className="space-y-3">
          <label className="block text-sm">Recipient verification<select value={channel} onChange={event => setChannel(event.target.value === 'PHONE' ? 'PHONE' : 'EMAIL')} className={field}>
            <option value="EMAIL">Email address</option><option value="PHONE">International phone number</option>
          </select></label>
          <label className="block text-sm">{channel === 'EMAIL' ? 'Recipient email' : 'Recipient phone'}<input key={channel} name="recipient" type={channel === 'EMAIL' ? 'email' : 'tel'} className={field} required maxLength={254} autoComplete="off" /></label>
          <label className="block text-sm">Expires in hours<input name="expiry" type="number" min={1} max={168} defaultValue={24} className={field} required /></label>
          <label className="block text-sm">Reason<textarea name="reason" className={field} required maxLength={1000} /></label>
        </fieldset>
        <button type="submit" className={button} disabled={busy}>{issueUnconfirmed && !busy ? 'Retry issuance' : 'Issue invitation'}</button>
      </form>}
      {error && <p role="alert" className="text-sm text-red-800">{error}</p>}
      <button type="button" className={button} disabled={busy} onClick={close}>Close invitation panel</button>
    </>}
  </section>;
}
