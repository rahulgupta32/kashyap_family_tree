export interface IssuePersonInvitationDto {
  creationKey: string;
  personId: string;
  recipient: { channel: 'EMAIL' | 'PHONE'; value: string };
  expiresInHours?: number;
  reason: string;
}
export interface PersonInvitationReceiptDto {
  id: string;
  expiresAt: string;
  status: 'PENDING' | 'EXPIRED' | 'REVOKED' | 'REDEEMED';
  /** Returned on first issuance only. Never include in logs, analytics or URLs. */
  token?: string;
  alreadyIssued: boolean;
  tokenRecovery: 'RETURNED_ONCE' | 'REVOKE_AND_REISSUE';
}
export interface RedeemPersonInvitationDto { token: string; }
export interface PersonInvitationRedemptionDto { status: 'LINKED'; personId: string; alreadyRedeemed: boolean; }
