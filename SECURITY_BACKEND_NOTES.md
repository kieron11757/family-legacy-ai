# Security Backend Notes

## Trusted Invite Acceptance Path

This app now expects invite acceptance to be completed through a trusted backend endpoint.

Set this build setting in both Debug and Release:

- FIREBASE_ACCEPT_INVITE_FUNCTION_URL

The value should be an HTTPS Cloud Function endpoint that:

1. Verifies auth token and invite code
2. Verifies invite is pending and email-scoped to the caller
3. Writes member doc under familyGroups/{familyID}/members/{uid}
4. Updates invite status to accepted with acceptedAt and acceptedByUid
5. Executes writes atomically

The app sends:

- inviteCode
- familyID
- role

in JSON with Bearer auth from Firebase ID token.

If this URL is missing, invite acceptance is blocked on the client with a clear error.
