# Smart Café — Mobile (Flutter)

Customer and waiter app for the Smart Café Management System.
Backend: `feature/spring-boot-backend` branch, `backend/` folder (Swagger: `http://localhost:8080/swagger-ui.html`).

## Modes

| Mode | Sign-in | Identity |
|---|---|---|
| Customer | None | `guestSessionId` (UUID) generated once and kept in `SharedPreferences` |
| Waiter | `POST /api/auth/login` | JWT kept in `flutter_secure_storage`; only `WAITER` / `MANAGER` roles |

Waiter test accounts: `Satasalan@smartcafe.com`, `Mefe@smartcafe.com`, `Yduzgun@smartcafe.com` (password `waiter123`).

## Run

```powershell
flutter pub get
flutter run
```

The API address defaults to `http://10.0.2.2:8080` on the Android emulator and `http://localhost:8080` elsewhere.
On a real phone, pass your computer's local IP:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8080
```

## Tests

```powershell
flutter analyze
flutter test
```

## Layout

```
lib/
  core/api/        ApiClient (Dio, JWT, ApiException) and SmartCafeApi (all endpoints)
  core/storage/    SessionStore (guest id, mode, JWT)
  core/theme.dart  Design System colours, timer and alert colours
  models/          DTOs from openapi.json
  state/           AppSession (mode switching, login/logout)
  features/        Screens per flow
```
