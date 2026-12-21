# Smart Café Management System

An end-to-end café ordering, table session tracking, kitchen/service workflow, management, and allergen-safe AI menu recommendation platform supporting **customers**, **waiters**, **baristas**, and **managers**.

Developed as a Software Engineering project at **Sakarya University**.

---

## Tech Stack

| Layer | Technologies |
| --- | --- |
| **Backend** (`backend/`) | Java 17 (CI builds on JDK 21), Spring Boot 3.3.5 (Web, Data JPA, Security, Validation, Actuator), JJWT 0.12.6, springdoc-openapi 2.6.0 (Swagger UI), Maven, Docker (`eclipse-temurin:17-jre-alpine`) |
| **Web Frontend** (`smart-cafe-web/`) | React 19, Vite 8, React Router 7, CSS, `qrcode.react` 4.2, ESLint 10, Vercel SPA rewrite config (`vercel.json`) |
| **Mobile App** (`smart-cafe-mobile/`) | Flutter (Dart SDK `^3.8.0`), `dio`, `provider`, `mobile_scanner`, `shared_preferences`, `flutter_secure_storage`, `uuid`, `intl`, `google_fonts` |
| **Database** | PostgreSQL 16 (`postgres:16-alpine`), schema and seed data managed via `backend/smartcafe_init.sql` (`spring.jpa.hibernate.ddl-auto: validate`), 12 tables, custom enums (`order_status`, `table_status`, `staff_role`) |
| **AI Menu Assistant** | Multi-provider fallback chain — Groq (`qwen/qwen3.8-27b`, 4 s timeout) → Ollama (`llama3.2:1b`, optional Docker Compose profile) → deterministic rule-based fallback within a 6 s total budget |
| **CI/CD** | GitHub Actions (`.github/workflows/ci.yml`) — backend Maven/PostgreSQL tests, React web build, Flutter analyze/test/debug APK build |

---

## Repository Structure

```text
Smart_Cafe_Management_System/
├── .github/
│   └── workflows/
│       └── ci.yml                  # CI pipeline (backend, web, mobile)
├── backend/
│   ├── docker/initdb/              # Creates and seeds smartcafe_test on first boot
│   ├── src/
│   │   ├── main/java/com/smartcafe/
│   │   │   ├── config/             # Security, CORS, OpenAPI, Web, App & LLM properties
│   │   │   ├── controller/         # 9 REST controllers (guest, AI, staff, admin)
│   │   │   ├── dto/                # Request/response records
│   │   │   ├── entity/             # JPA entities (12 tables)
│   │   │   ├── enums/              # OrderStatus, StaffRole, TableStatus
│   │   │   ├── exception/          # Custom exceptions & GlobalExceptionHandler
│   │   │   ├── repository/         # Spring Data JPA repositories
│   │   │   ├── scheduler/          # Order expiration & table timeout alert jobs
│   │   │   ├── security/           # JWT filter & StaffUserDetailsService
│   │   │   └── service/            # Business logic, simulated payment & AI pipeline
│   │   ├── main/resources/
│   │   │   ├── application.yml
│   │   │   └── db/smartcafe_init.sql
│   │   └── test/                   # Unit & PostgreSQL integration tests
│   ├── docker-compose.yml          # PostgreSQL 16 + optional Ollama profile
│   ├── Dockerfile                  # Multi-stage Java 17 image
│   ├── openapi.json                # Exported OpenAPI specification
│   ├── pom.xml
│   └── smartcafe_init.sql          # Authoritative schema + seed script
├── smart-cafe-web/
│   ├── src/
│   │   ├── components/             # Shared headers, allergen filter, admin forms, notices
│   │   ├── pages/                  # Customer, Barista, and Manager views
│   │   ├── services/               # REST API client, session helpers, auto-extend hook
│   │   └── styles/                 # Page-scoped CSS
│   ├── .env.example
│   ├── package.json
│   ├── README.md
│   └── vercel.json
├── smart-cafe-mobile/
│   ├── lib/
│   │   ├── core/                   # Dio API client, config, theme, timers, secure storage
│   │   ├── features/               # Start, customer (QR/menu/AI/cart/orders), waiter flows
│   │   ├── models/                 # Dart DTOs
│   │   ├── state/                  # Provider state notifiers (session, cart, table, waiter)
│   │   └── widgets/                # Reusable UI widgets
│   ├── test/                       # Flutter unit & widget tests
│   ├── pubspec.yaml
│   └── README.md
└── docs/
    ├── AI_ASSISTANT.md             # AI architecture, safety layers, Ollama/Render setup
    ├── erd.png                     # Database ER diagram
    └── ui-ux/                      # Design system, SVG exports, interactive prototype, QA docs
```

---

## Database Schema

The PostgreSQL 16 schema is defined in [`backend/smartcafe_init.sql`](backend/smartcafe_init.sql) with 12 normalized tables and 3 custom enum types (`order_status`, `table_status`, `staff_role`).

![Smart Café Database ER Diagram](docs/erd.png)

---

## Key Features

### Customer (React Web & Flutter Mobile)
- **Table Check-In**: Join via QR code (camera scanner on mobile, `/t/:token` route on web) or 4-digit fallback code. Supports multiple guests joining the same `OCCUPIED` table without resetting the session timer.
- **Shared Table Session Timer**:
  - Initial **5-minute** session window with a one-time **+3-minute** extension (manual or client-triggered automatic extension when the initial 5 minutes expire, showing a dismissible notification).
  - Timer clears after the first `PAID` order so seated guests can place additional orders.
  - Expired sessions block new orders, payments, and AI requests.
- **Digital Menu & Customization**: Category filtering, word-start/prefix search, allergen exclusion (`TREE_NUTS`, `PEANUTS`, `DAIRY`, `GLUTEN`, `SOY`, `EGGS`), size selection (`S`/`M`/`L` or `Single`/`Double`), exclusive milk option selection alongside multi-select add-ons, and removable ingredients.
- **Cart, Checkout & Tracking**: Customer notes, atomic server-side stock decrement and pricing, 5-minute payment review window (capped by remaining table session time on the client), simulated card payment with automatic formatting and decline/retry handling, digital receipt, live order tracking (`UNDER_REVIEW` → `PAID` → `PREPARING` → `READY` → `SERVED`), order cancellation (restores stock for `UNDER_REVIEW` orders), and live table availability map.

### Barista (React Web — `/barista`)
- JWT-authenticated staff login (`/staff/login`).
- Live FIFO queue of `PAID` and `PREPARING` orders with full customization details, add-ons, removed ingredients, and customer notes.
- Order status transitions: `PAID` → `PREPARING` → `READY`.

### Waiter (Flutter Mobile — `WAITER` role)
- JWT-authenticated waiter mode stored in `flutter_secure_storage` (the mobile app restricts sign-in to `WAITER` accounts; managers and baristas use the web panel).
- Auto-polling dashboard (every 3 seconds) showing `READY` orders with delivery confirmation (`READY` → `SERVED`).
- Expired table-session timeout alerts (flagged by the backend `TableSessionAlertScheduler`).
- Interactive 12-table live map with single-tap vacate action (`PATCH /api/waiter/tables/{tableId}/vacant`), blocked when active or unpaid orders exist.

### Manager / Admin (React Web — `/admin`)
- Daily sales summary dashboard (orders, revenue, occupied tables, low-stock alerts).
- Menu item CRUD, availability toggles, stock/low-stock management, product image upload (JPEG/PNG/WebP, max 5 MB), allergen/add-on assignments, and add-on creation & deletion.
- Table status management (`VACANT`, `OCCUPIED`, `RESERVED`), including a confirmed force-override (`force: true`) when active orders exist (preserving order and payment records).
- Table QR code display and rotation (`POST /api/admin/tables/{tableId}/rotate-qr`, regenerates QR token and 4-digit fallback code).

### AI Menu Assistant
- Endpoint: `POST /api/ai/recommend` with persistent chat history (`GET /api/ai/history`, stored in `ai_chat_log`).
- Responds in the customer's language (English or Turkish) with prices in TRY.
- **Deterministic allergen safety** (never delegated to the LLM):
  1. `AllergenMentionDetector` extracts allergies mentioned directly in the chat message (English and Turkish).
  2. `AllergenSafetyFilter` removes unavailable, out-of-stock, and allergen-containing items (including `contains_trace`) via SQL and ingredient keyword scanning, and filters add-ons accordingly.
  3. The LLM only receives the filtered safe menu.
  4. Returned item IDs are validated against the safe list.
  5. `ReplySafetyGuard` replaces any reply text that references an unsafe item or allergen keyword with a safe template.
- **Provider fallback chain** (6 s total budget): Groq (`qwen/qwen3.8-27b`) → Ollama (`llama3.2:1b`) → rule-based scoring. See [docs/AI_ASSISTANT.md](docs/AI_ASSISTANT.md) for full details.

---

## Getting Started / Local Setup

### Prerequisites
- **Docker Desktop** (for PostgreSQL 16 and optional local Ollama)
- **Java 17+** and **Maven**
- **Node.js** and **npm**
- **Flutter SDK** (Dart `^3.8.0`)

### 1. Database & Backend (`backend/`)

```bash
cd backend

# Start PostgreSQL 16 (seeds `smartcafe` and `smartcafe_test` on first boot)
docker compose up -d

# Optional: also start local Ollama (pulls llama3.2:1b, ~1.3 GB, on first start)
# docker compose --profile ollama up -d

# Verify containers are healthy
docker compose ps

# Run the Spring Boot backend on http://localhost:8080
mvn spring-boot:run
```

Useful local URLs:
- Swagger UI: `http://localhost:8080/swagger-ui.html`
- OpenAPI JSON: `http://localhost:8080/v3/api-docs`
- Health Check: `http://localhost:8080/actuator/health`

Run backend unit and integration tests (uses `smartcafe_test`; Groq and Ollama are disabled in the `test` profile):

```bash
mvn clean test
```

*(Optional)* To enable Groq locally before starting the backend:

```bash
# macOS / Linux
export GROQ_API_KEY="your-groq-api-key"

# PowerShell
$env:GROQ_API_KEY="your-groq-api-key"
```

### 2. React Web Frontend (`smart-cafe-web/`)

```bash
cd smart-cafe-web

# Optional: copy .env.example to .env.local to override VITE_API_URL
cp .env.example .env.local

npm ci
npm run dev
```

Runs at `http://localhost:5173` (expects backend at `http://localhost:8080` by default).

Web routes:

| Route | Description |
| --- | --- |
| `/` | Welcome & 4-digit table code entry |
| `/t/:token` | QR code table entry |
| `/menu`, `/menu/:id` | Digital menu & product details |
| `/cart` | Shopping cart & simulated payment |
| `/orders` | Digital receipt & order tracking |
| `/ai` | AI menu assistant |
| `/map` | Live table availability map |
| `/staff/login` | Staff JWT login |
| `/barista` | Barista order queue |
| `/admin` | Manager dashboard & management panel |

Build and lint:

```bash
npm run lint
npm run build
```

### 3. Flutter Mobile App (`smart-cafe-mobile/`)

```bash
cd smart-cafe-mobile

flutter pub get
flutter run
```

The API base URL defaults to `http://10.0.2.2:8080` on the Android emulator and `http://localhost:8080` on other platforms. For a physical device on your local network:

```bash
flutter run --dart-define=API_BASE_URL=http://<YOUR_LAN_IP>:8080
```

Analyze and test:

```bash
flutter analyze
flutter test
```

### Seeded Local Test Accounts & Sample Tables

Seeded automatically by `backend/smartcafe_init.sql` (test passwords verified in `SmartCafeIntegrationTest.java` and `smart-cafe-mobile/README.md`):

| Role | Email | Password |
| --- | --- | --- |
| `MANAGER` | `Gcem@smartcafe.com` | `manager123` |
| `BARISTA` | `Maksu@smartcafe.com` | `barista123` |
| `WAITER` | `Satasalan@smartcafe.com` | `waiter123` |
| `WAITER` | `Mefe@smartcafe.com` | `waiter123` |
| `WAITER` | `Yduzgun@smartcafe.com` | `waiter123` |

The database seeds 12 tables (`T01`–`T12`) and 19 menu items (18 available by default; **Almond Croissant** starts out of stock). Example table codes:
- `T01`: code `4821` / token `QR_T01_4821`
- `T08`: code `9036` / token `QR_T08_9036`
- `T12`: code `8472` / token `QR_T12_8472`

---

## Key REST API Endpoints

Verified against `backend/src/main/java/com/smartcafe/controller/` and `SecurityConfig.java`.

### Authentication
| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `POST` | `/api/auth/login` | Public | Staff login; issues JWT for `MANAGER`, `BARISTA`, or `WAITER` |

### Tables (Guest)
| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `POST` | `/api/tables/enter` | Public | Enter a table via `qrToken` or 4-digit `fallbackCode` (joins active session if `OCCUPIED`) |
| `POST` | `/api/tables/{tableId}/extend` | Public | Extend an active table session once by +3 minutes |
| `GET` | `/api/tables/map` | Public | Live status map of all active tables |
| `GET` | `/api/tables/{tableId}` | Public | Single table status and remaining session seconds |

### Menu (Guest)
| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `GET` | `/api/menu` | Public | List menu items (optional `category`, `excludeAllergens` params) |
| `GET` | `/api/menu/{id}` | Public | Get menu item details |
| `GET` | `/api/menu/categories` | Public | List menu categories |
| `GET` | `/api/menu/allergens` | Public | List defined allergens |
| `GET` | `/api/menu/add-ons` | Public | List menu add-ons |

### Orders & Payments (Guest)
| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `POST` | `/api/orders` | Public | Create `UNDER_REVIEW` order (atomic stock decrement, server-side pricing) |
| `GET` | `/api/orders` | Public | List orders for a `guestSessionId` (optional `tableId`) |
| `GET` | `/api/orders/{orderId}` | Guest session / Staff JWT | Get order details (requires matching `guestSessionId` or staff JWT) |
| `POST` | `/api/orders/{orderId}/cancel` | Public | Cancel an `UNDER_REVIEW` order and restore stock |
| `POST` | `/api/payments/simulate` | Public | Simulated card payment (Luhn, `MM/YY`, CVV; cards ending in `0000` return `402`) |

### AI Menu Assistant
| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `POST` | `/api/ai/recommend` | Public | Generate allergen-safe recommendations and log to `ai_chat_log` |
| `GET` | `/api/ai/history` | Public | Retrieve chat history (`tableId`, `guestSessionId`) |

### Barista
| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `GET` | `/api/barista/orders` | `BARISTA`, `MANAGER` | List `PAID` and `PREPARING` orders in FIFO order |
| `PATCH` | `/api/barista/orders/{id}/status` | `BARISTA`, `MANAGER` | Transition `PAID` → `PREPARING` or `PREPARING` → `READY` |

### Waiter
| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `GET` | `/api/waiter/orders/ready` | `WAITER`, `MANAGER` | List `READY` orders ordered by table number |
| `PATCH` | `/api/waiter/orders/{id}/serve` | `WAITER`, `MANAGER` | Mark a `READY` order as `SERVED` |
| `GET` | `/api/waiter/alerts` | `WAITER`, `MANAGER` | List `OCCUPIED` tables with expired session alerts |
| `PATCH` | `/api/waiter/tables/{tableId}/vacant` | `WAITER`, `MANAGER` | Mark table `VACANT` when no active/unpaid orders exist |

### Admin (Manager)
| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `GET` | `/api/admin/tables` | `MANAGER` | List all tables including QR tokens and fallback codes |
| `POST` | `/api/admin/tables/{tableId}/rotate-qr` | `MANAGER` | Rotate a table's QR token and 4-digit fallback code |
| `PATCH` | `/api/admin/tables/{tableId}/status` | `MANAGER` | Update table status (`VACANT`, `OCCUPIED`, `RESERVED`; supports `force`) |
| `POST` | `/api/admin/menu` | `MANAGER` | Create a menu item |
| `PUT` | `/api/admin/menu/{id}` | `MANAGER` | Update a menu item |
| `PATCH` | `/api/admin/menu/{id}/availability` | `MANAGER` | Toggle `isAvailable` |
| `DELETE` | `/api/admin/menu/{id}` | `MANAGER` | Delete a menu item |
| `POST` | `/api/admin/menu/{id}/image` | `MANAGER` | Upload menu item image (`multipart/form-data`, max 5 MB) |
| `POST` | `/api/admin/add-ons` | `MANAGER` | Create a menu add-on |
| `DELETE` | `/api/admin/add-ons/{id}` | `MANAGER` | Delete a menu add-on |
| `GET` | `/api/admin/summary/daily` | `MANAGER` | Daily orders, revenue, occupied tables, and low-stock summary |

### Docs & Operations
| Method | Endpoint | Access | Description |
| --- | --- | --- | --- |
| `GET` | `/swagger-ui.html` | Public | Interactive Swagger UI |
| `GET` | `/v3/api-docs` | Public | OpenAPI 3 specification |
| `GET` | `/actuator/health`, `/actuator/info` | Public | Service health and info |

---

## Environment Variables

### Backend Runtime (`backend/src/main/resources/application.yml`)

| Variable | Default | Purpose |
| --- | --- | --- |
| `DB_URL` | `jdbc:postgresql://localhost:5432/smartcafe` | PostgreSQL JDBC URL |
| `DB_USERNAME` | `smartcafe` | PostgreSQL username |
| `DB_PASSWORD` | `smartcafe` | PostgreSQL password |
| `PORT` | `8080` | HTTP server port |
| `JWT_SECRET` | dev fallback in `application.yml` | HS256 signing secret (override in production; at least 32 bytes) |
| `JWT_EXPIRATION_MINUTES` | `480` | JWT token lifetime in minutes |
| `UPLOAD_DIR` | `./uploads` | Directory for uploaded menu images |
| `GROQ_API_KEY` | empty | Groq API key; empty disables Groq |
| `OLLAMA_BASE_URL` | `http://localhost:11434` | Local Ollama server URL |
| `APP_AI_LLM_CLOUD_ENABLED` | `true` | Set `false` to skip Groq |
| `APP_AI_LLM_OLLAMA_ENABLED` | `true` | Set `false` where Ollama is unavailable (e.g., Render) |

### Backend Integration Tests (`backend/src/test/resources/application-test.yml`)

| Variable | Default | Purpose |
| --- | --- | --- |
| `TEST_DB_URL` | `jdbc:postgresql://localhost:5432/smartcafe_test` | Test PostgreSQL JDBC URL |
| `TEST_DB_USERNAME` | `smartcafe` | Test database username |
| `TEST_DB_PASSWORD` | `smartcafe` | Test database password |

### React Web (`smart-cafe-web/.env.example`)

| Variable | Default | Purpose |
| --- | --- | --- |
| `VITE_API_URL` | `http://localhost:8080` | Backend REST API base URL |

### Flutter Mobile (`smart-cafe-mobile/lib/core/config.dart`)

| Flag (`--dart-define`) | Default | Purpose |
| --- | --- | --- |
| `API_BASE_URL` | `http://10.0.2.2:8080` (Android emulator) / `http://localhost:8080` (other) | Backend REST API base URL |

---

## Notes & Known Limitations

- **Simulated Payments**: No real payment gateway is integrated. `POST /api/payments/simulate` validates card length (16 digits), Luhn checksum, `MM/YY` expiry, and 3-digit CVV; card numbers ending in `0000` intentionally return HTTP `402 Payment Required` to simulate a declined card.
- **Client-Triggered Automatic +3 Min Extension**: The one-time automatic 3-minute table session extension is triggered by the active Web (`useAutomaticTableExtension`) or Mobile (`TableSession`) client calling `POST /api/tables/{tableId}/extend` when the initial 5-minute window ends. If no client is active, the backend `TableSessionAlertScheduler` flags `waiter_alert_sent=true` after expiry.
- **Render Free-Tier Cold Starts & AI Deployment**: Free Render backend instances sleep when idle, so the first request can take 1–3 minutes. Ollama is not deployed on Render (the 512 MB RAM free plan cannot hold `llama3.2:1b`); production uses `APP_AI_LLM_OLLAMA_ENABLED=false` with a **Groq → rule-based** chain.
- **Mobile Staff Role Restriction**: Although `/api/waiter/**` allows both `WAITER` and `MANAGER` roles on the backend, the Flutter mobile app intentionally restricts staff sign-in to `WAITER` accounts; managers and baristas use the React web panel.
- **QR Code Origin**: The web manager panel generates table QR links using the current frontend origin. Scanning from other devices requires a reachable frontend URL.
- **Manager Dashboard Presentation Date**: As noted in `smart-cafe-web/README.md`, the manager dashboard displays the project presentation date (`December 22, 2026`) without altering actual sales data.
- **Schema & File Storage**: Hibernate runs with `ddl-auto: validate` (all schema changes belong in `backend/smartcafe_init.sql`). Uploaded menu images are saved on the local filesystem under `UPLOAD_DIR` (default `./uploads`).
- **UI/UX Prototypes**: Design assets in `docs/ui-ux/` (`.penpot`, SVGs, and interactive HTML prototype) represent the design handoff baseline and may differ slightly from the live implementation.

---

## Team

**Sakarya University — Software Engineering**

- **Gürbüz Cem Çiven** (`Gurbey23`) — Backend & Database (Spring Boot, PostgreSQL)
- **Safiye Ataşalan** (`safiyeatasalan`) — Web Frontend Lead (React + Vite)
- **Mehmet Efe Palta** (`mefepalta`) — Mobile App (Flutter — Customer & Waiter)
- **Birce Duasu Hasçelik** (`birce99`) — AI Menu Assistant (Groq, Ollama, Allergen Safety)
- **Metehan Aksu** (`mthnaksu`) — CI/CD Pipeline & Automated Testing
- **Kevser Naz Gümüş** (`kngumus`) — UI/UX Design, Interactive Prototype & QA/UAT Documentation
- **Yiğit Düzgün** (`YigitDuzgun`) — Database Schema & SQL Creation (PostgreSQL)
