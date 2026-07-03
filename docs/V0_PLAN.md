# OneSports V0 Build Plan

## Thinking

V0 should prove one loop: a local organizer can publish an event, nearby players can discover it on a map, and registrations can move through a payment link. The product should feel premium, but the architecture must stay simple enough to ship quickly.

Key constraints:

- No role gate. Every authenticated user can create and participate.
- No AI/RAG in V0. Event creation is manual and predictable.
- No paid map SDK. Use OpenStreetMap-compatible tiles through `flutter_map`.
- No client-trusted payments. Stripe success must be verified by webhook before Firestore registration status becomes paid.
- No marketplace payout automation in V0. Payouts remain manual.

## Planning

### App Architecture

- `lib/app`: app shell and router.
- `lib/core`: theme tokens, reusable glass/neon widgets, constants, utilities.
- `lib/firebase`: Firebase options placeholder.
- `lib/features/auth`: auth repository and auth gate.
- `lib/features/events`: event model, repository, discovery screen, creation screen.
- `lib/features/payments`: payment repository for callable Cloud Functions.
- `functions/src`: server-side payment and event microservice boundaries.

### State Management

Riverpod is used for dependency injection and async state. It keeps repositories testable and lets discovery, auth, and payment flows handle loading/error states without large global mutable objects.

### Firestore Schema

`users/{userId}`

- `displayName`
- `email`
- `phoneNumber`
- `photoUrl`
- `createdAt`
- `updatedAt`

`events/{eventId}`

- `title`
- `sport`
- `description`
- `venueName`
- `address`
- `geo`: `{ lat, lng }`
- `startsAt`
- `entryFeePaise`
- `capacity`
- `registeredCount`
- `createdBy`
- `status`: `draft | published | cancelled | completed`
- `createdAt`
- `updatedAt`

`events/{eventId}/registrations/{registrationId}`

- `userId`
- `quantity`
- `amountPaise`
- `status`: `pending | paid | failed | refunded`
- `stripeSessionId`
- `stripePaymentLink`
- `createdAt`
- `updatedAt`

### Cloud Functions

- `createPaymentLink`: validates auth, checks event availability, creates a pending registration, creates a Stripe checkout/payment link, returns the URL.
- `stripeWebhook`: verifies Stripe signature, marks registrations paid only after receiving a trusted paid event.
- `publishEventGuard`: future boundary for moderation/rate limiting if event spam appears.

## Build Order

1. Run `flutterfire configure`.
2. Confirm the app boots with Firebase initialized.
3. Enable Google Auth and Phone Auth in Firebase Console.
4. Seed Firestore with 10 real local events and verify markers.
5. Deploy Functions to a Firebase project and test payment webhook in Stripe CLI.
