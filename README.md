# OneSports V0

OneSports is a Flutter + Firebase V0 for hyper-local competitive sports and events. It is intentionally scoped: no AI/RAG, no role-based onboarding, no automated brackets, and no Stripe Connect escrow yet. Any signed-in user can discover, create, and register for events.

## V0 Scope

- Firebase Auth foundation with Google sign-in and phone auth repository hooks.
- Firestore-backed event discovery with offline persistence.
- Free map stack using `flutter_map` with OpenStreetMap/CartoDB Dark Matter tiles.
- Marker clustering for dense local event maps.
- Manual event creation form: title, sport, date, location, entry fee, capacity, and description.
- Stripe Payment Link creation through Firebase Cloud Functions.
- Stripe webhook placeholder that verifies payment server-side before marking registrations paid.

## Required Local Setup

1. Install Flutter 3.29+ and Dart 3.7+.
2. Run `flutterfire configure` to generate real Firebase platform files.
3. Replace the placeholder values in `lib/firebase/firebase_options.dart` or overwrite it with FlutterFire output.
4. Install Firebase CLI: `npm install -g firebase-tools`.
5. Install Function dependencies:

```powershell
cd functions
npm install
```

6. Install Flutter dependencies:

```powershell
flutter pub get
```

## Run

```powershell
flutter run
```

## Firebase Function Configuration

Set secrets before deploying:

```powershell
firebase functions:secrets:set STRIPE_SECRET_KEY
firebase functions:secrets:set STRIPE_WEBHOOK_SECRET
```

Deploy:

```powershell
firebase deploy --only firestore,functions
```

## Notes

The repository was initialized from an empty GitHub remote. Android, iOS, and web platform folders are committed. Firebase project identifiers are intentionally placeholders until you run FlutterFire for the real project.
