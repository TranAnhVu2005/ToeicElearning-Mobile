# TOEIC Learning Mobile

Native Flutter client for the existing TOEIC Learning Spring Boot API (Android and iOS).

## Configure the API

Copy `.env.example` to `.env` for local development. Keep `.env` private and out of Git.

- Android emulator: `API_BASE_URL=http://10.0.2.2:8080/api`
- iOS simulator: `API_BASE_URL=http://localhost:8080/api`
- Android phone over USB: run `adb reverse tcp:8080 tcp:8080` and use `API_BASE_URL=http://127.0.0.1:8080/api`

The backend must be running and reachable at the selected host and port.

## Run

```powershell
flutter pub get
flutter run
```

## Validate and build Android

```powershell
flutter analyze
flutter build apk --debug
```

The debug APK is written to `build/app/outputs/flutter-apk/app-debug.apk`.

## Repository layout

- `lib/`: app source, organized by feature with shared core services.
- `assets/images/`: runtime images grouped by feature.
- `docs/api/`: API contract, data models, and sanitized response examples.
- `docs/product/`: scope, screens, routes, and business rules.
- `docs/design/`: Editorial system, mobile adaptation, reference screenshots and asset provenance.
- `docs/planning/`: phases, feature tracking, and open questions.
- `android/` and `ios/`: native platform projects.

JWTs are stored with `flutter_secure_storage`. Build output, tool state, dependencies, and `.env` are excluded from Git.
