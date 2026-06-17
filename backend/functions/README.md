# Family Legacy AI Cloud Functions

This folder contains trusted backend endpoints used by the iOS app.

## Deploy prerequisites

1. Install Firebase CLI
2. Authenticate: `firebase login`
3. Select project: `firebase use <project-id>`
4. Install deps in this folder: `npm install`

## Build and deploy

```bash
npm run build
npm run deploy
```

## Invite acceptance endpoint

Function name: `acceptFamilyInvite`

After deployment, configure the iOS build setting:

- `FIREBASE_ACCEPT_INVITE_FUNCTION_URL`

with the function HTTPS URL.

The iOS app sends:

- `inviteCode`
- `familyID`
- `role`

with Firebase Auth bearer token.
