# TOEIC Learning Mobile — Agent Guide

## Project scope
- Native Flutter client for Android and iOS using the existing Spring Boot backend. Do not modify the backend.
- Vietnamese UI with the Light Editorial design system.
- The canonical project specifications live in this repository's `docs/` tree.

## Documentation map
- `docs/product/OVERVIEW.md`: scope, roles, stack.
- `docs/architecture/ARCHITECTURE.md`: Flutter layout, packages, state, token handling.
- `docs/design/DESIGN_SYSTEM.md` and `docs/design/MOBILE_ADAPTATION.md`: design and mobile UX rules.
- `docs/product/NAVIGATION.md`: routes, bottom navigation, guards.
- `docs/api/API_CONTRACT.md` and `docs/api/DATA_MODELS.md`: allowed API and models.
- `docs/product/BUSINESS_RULES.md`: server-enforced and client-only rules.
- `docs/planning/FEATURE_MATRIX.md`, `docs/product/SCREENS.md`, `docs/planning/PLAN.md`: implementation status and acceptance.
- `docs/planning/OPEN_QUESTIONS.md`: unresolved API/product questions.
- `docs/design/reference/`: screenshots, asset provenance, and design references.

## Security and API rules
- Store JWT only in `flutter_secure_storage`; attach bearer auth except to login/register/Google auth endpoints.
- Clear credentials and redirect to login only on HTTP 401 or HTTP 403 with code 2009 (`USER_ACCOUNT_LOCKED`). A 403 for missing VIP/class access must not log out.
- Configure `API_BASE_URL` with `--dart-define` and `/api` suffix. Never hardcode secrets.
- Treat server responses as authoritative for access and scores.
- Exam sessions must use the documented create/restore endpoint, coalesced answer PATCH queue, and stable UUID v4 submission key.
- Interpret API LocalDateTime in Asia/Ho_Chi_Minh and render with `vi_VN`.
- Fetch private PDF bytes with JWT and render natively.
- Hide Nuna and stop microphone/TTS while the exam screen is active.

## Mobile UI rules
- Editorial palette and typography are described in `docs/design/DESIGN_SYSTEM.md`.
- Interactive targets must be at least 48x48dp. Use SafeArea and handle keyboard/back behavior.
- Lists support pull to refresh. Screens provide loading, empty, error with retry, and success states.

## Workflow
- Follow phases in `docs/planning/PLAN.md` and update `docs/planning/FEATURE_MATRIX.md` as features are completed.
- Use only documented endpoints and data models. Record contract gaps in `docs/planning/OPEN_QUESTIONS.md`.
