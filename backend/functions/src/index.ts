import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, Timestamp, getFirestore } from 'firebase-admin/firestore';
import { onRequest } from 'firebase-functions/v2/https';
import { logger } from 'firebase-functions';

initializeApp();

const db = getFirestore();

type InviteRole = 'owner' | 'editor' | 'viewer';

type AcceptInviteBody = {
  inviteCode?: string;
  familyID?: string;
  role?: InviteRole;
};

function normalizeEmail(email?: string): string {
  return (email ?? '').trim().toLowerCase();
}

export const acceptFamilyInvite = onRequest({ cors: true }, async (req, res) => {
  if (req.method !== 'POST') {
    res.status(405).send('Method not allowed');
    return;
  }

  try {
    const authHeader = req.headers.authorization ?? '';
    const idToken = authHeader.startsWith('Bearer ') ? authHeader.slice('Bearer '.length) : '';
    if (!idToken) {
      res.status(401).send('Missing bearer token');
      return;
    }

    const decoded = await getAuth().verifyIdToken(idToken);
    const uid = decoded.uid;
    const callerEmail = normalizeEmail(decoded.email);

    const body = (req.body ?? {}) as AcceptInviteBody;
    const inviteCode = (body.inviteCode ?? '').trim().toUpperCase();
    const expectedFamilyID = (body.familyID ?? '').trim();

    if (!inviteCode || !expectedFamilyID) {
      res.status(400).send('inviteCode and familyID are required');
      return;
    }

    const inviteRef = db.collection('familyInvites').doc(inviteCode);
    const memberRef = db.collection('familyGroups').doc(expectedFamilyID).collection('members').doc(uid);
    const membershipRef = db.collection('userMemberships').doc(uid);

    await db.runTransaction(async (tx) => {
      const inviteSnap = await tx.get(inviteRef);
      if (!inviteSnap.exists) {
        throw new Error('Invite not found');
      }

      const invite = inviteSnap.data() as {
        familyID?: string;
        email?: string;
        role?: InviteRole;
        status?: string;
        expiresAt?: Timestamp;
      };

      if (invite.familyID !== expectedFamilyID) {
        throw new Error('Invite family mismatch');
      }

      if (normalizeEmail(invite.email) !== callerEmail) {
        throw new Error('Invite email mismatch');
      }

      if (invite.status !== 'pending') {
        throw new Error('Invite is not pending');
      }

      if (invite.expiresAt && invite.expiresAt.toMillis() <= Date.now()) {
        throw new Error('Invite expired');
      }

      const grantedRole: InviteRole = invite.role ?? 'viewer';

      tx.set(memberRef, {
        email: decoded.email ?? null,
        role: grantedRole,
        joinedAt: FieldValue.serverTimestamp()
      }, { merge: true });

      tx.set(inviteRef, {
        status: 'accepted',
        acceptedByUid: uid,
        acceptedAt: FieldValue.serverTimestamp()
      }, { merge: true });

      const membershipSnap = await tx.get(membershipRef);
      const current = membershipSnap.exists ? (membershipSnap.data() as { familyIDs?: string[] }) : {};
      const familyIDs = Array.isArray(current.familyIDs) ? current.familyIDs : [];

      if (!familyIDs.includes(expectedFamilyID)) {
        familyIDs.push(expectedFamilyID);
      }

      tx.set(membershipRef, {
        familyIDs,
        activeFamilyID: expectedFamilyID
      }, { merge: true });
    });

    res.status(200).json({ ok: true, inviteCode, familyID: expectedFamilyID });
  } catch (error) {
    logger.error('acceptFamilyInvite failed', error);
    const message = error instanceof Error ? error.message : 'Unexpected error';
    res.status(400).send(message);
  }
});
