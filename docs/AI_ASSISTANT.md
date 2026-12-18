# Smart Cafe – AI Menu Assistant

The AI menu assistant (`POST /api/ai/recommend`) answers customer questions about the menu and recommends products.
It always respects the customer's allergens: allergen safety is enforced by deterministic code, never left to the LLM.

The menu has 19 products; 18 of them can be ordered by default (Almond Croissant is out of stock and unavailable).

## Architecture

```mermaid
flowchart TD
    Q[Customer question + selected allergen filters] --> D[AllergenMentionDetector<br/>allergies written in the message]
    D --> F[AllergenSafetyFilter<br/>SQL + ingredient keyword filter]
    F --> C[MenuContextBuilder<br/>safe items, prices, ingredients, sizes, add-ons]
    C --> G{Groq<br/>max 4 s}
    G -- ok --> V[ID check + ReplySafetyGuard]
    G -- error / timeout / 429 --> O{Ollama<br/>remaining time, 6 s total}
    O -- ok --> V
    O -- error / timeout --> R[Rule-based fallback]
    R --> V
    V --> A[Response + ai_chat_log]
```

| Provider | When it answers | Reply text |
|---|---|---|
| Groq (`qwen/qwen3.8-27b`) | `GROQ_API_KEY` is set and Groq answers within 4 s | Model's natural reply, in the customer's language |
| Ollama (`llama3.2:1b`) | Groq is unavailable, Ollama is running | Fixed template built from the verified items |
| Rule-based | Both LLMs fail or no time is left | Fixed template from keyword scoring |

The `provider` field of every response shows which one answered.

## Safety layers

1. **Allergies in the message:** `AllergenMentionDetector` adds allergens the customer writes in the chat ("I'm allergic to peanuts", "fıstık alerjim var", "gluten-free"), even if no filter is selected.
2. **Deterministic filter:** `AllergenSafetyFilter` removes unavailable, out-of-stock and allergen-containing items (including `contains_trace`) with SQL, then scans `ingredients` for allergen keywords. Add-ons are filtered too (e.g. Almond Milk is hidden for `TREE_NUTS`).
3. **The LLM only sees safe items:** the prompt contains the filtered menu only.
4. **ID verification:** every returned item ID is checked against the safe list; unknown IDs are dropped.
5. **Reply text check:** `ReplySafetyGuard` rejects reply text that mentions an unsafe menu item or an allergen keyword; a template reply is used instead.

## Running locally – step by step

### 0. Prerequisites

- Docker Desktop (running – the whale icon is visible in the menu bar)
- JDK 17 or newer and Maven
- Optional: a free Groq API key from https://console.groq.com (without it, the assistant uses Ollama or the rule-based fallback)

### 1. Go to the backend folder

```bash
cd Smart_Cafe_Management_System/backend
```

All commands below are run in this folder.

### 2. (Optional) Set the Groq API key

```bash
export GROQ_API_KEY="your-key"
```

Add the same line to `~/.zshrc` to keep it for new terminals. Never commit the key.

### 3. Start the containers

Database only:

```bash
docker compose up -d
```

Database + local Ollama (the first start downloads the ~1.3 GB model once; it is kept in the `smartcafe-ollama` volume):

```bash
docker compose --profile ollama up -d
```

If Ollama is already installed natively on your computer (e.g. `brew services start ollama`), you do not need the Docker profile; the backend uses `http://localhost:11434` either way. Do not run both at the same time – they use the same port. On a Mac, native Ollama is faster because containers cannot use the Apple GPU.

### 4. Wait until the containers are ready

```bash
docker compose ps
```

`smartcafe-postgres` (and `smartcafe-ollama`, if started) should show `healthy`. To follow the model download:

```bash
docker compose logs -f ollama
```

On the first start Postgres also creates and seeds the `smartcafe_test` database used by the integration tests.

### 5. Run the tests

```bash
mvn clean test
```

Groq and Ollama are disabled in the test profile, so tests are fast, deterministic and use no API quota.

### 6. Start the backend

```bash
mvn spring-boot:run
```

Wait for `Started SmartCafeApplication`. With Ollama running you will also see `Ollama modeli belleğe yüklendi: llama3.2:1b` (warm-up).

### 7. Try the assistant

In a second terminal:

```bash
curl -s -X POST http://localhost:8080/api/ai/recommend \
  -H "Content-Type: application/json" \
  -d '{"tableId":1,"guestSessionId":"demo","query":"I am allergic to peanuts, what sweet snack do you suggest?","selectedAllergens":[]}'
```

Expected: `"selectedAllergens":["PEANUTS"]` (detected from the message), no peanut products in `recommendedItems`, and `"provider":"groq"` (or `"ollama"` / `"rule-based"` depending on step 2–3).

To see the Ollama fallback, start the backend without the Groq key:

```bash
GROQ_API_KEY= mvn spring-boot:run
```

### 8. Stop

```bash
docker compose --profile ollama down
```

Add `-v` to also delete the database and the downloaded model (the next start recreates everything).

## Configuration

| Environment variable | Default | Purpose |
|---|---|---|
| `GROQ_API_KEY` | empty | Groq key; empty disables Groq |
| `OLLAMA_BASE_URL` | `http://localhost:11434` | Ollama address |
| `APP_AI_LLM_OLLAMA_ENABLED` | `true` | Set to `false` where no Ollama exists (e.g. Render) |
| `APP_AI_LLM_CLOUD_ENABLED` | `true` | Set to `false` to skip Groq |

Model names, timeouts and token limits are in `src/main/resources/application.yml` under `app.ai.llm`.

## Deployment (Render)

- Set `GROQ_API_KEY` and `APP_AI_LLM_OLLAMA_ENABLED=false` in the service's Environment settings, then redeploy.
- Ollama is not deployed: Render's free plan (512 MB RAM) cannot hold the model, and CPU-only inference on a paid 1-CPU plan would usually exceed the 6-second budget. On the live site the chain is Groq → rule-based.
- Free Render services sleep when idle; the first request can take 30–60 s.

## Design decisions

- **No vector RAG:** the whole safe menu (≤ 19 items, ~2–3k tokens) fits in the prompt, so retrieval with embeddings would add complexity and the risk of missing relevant items without any benefit.
- **Lightweight retrieval for Ollama:** the 1B model only gets the 6 most relevant items (keyword ranking from `RuleBasedLlmClient.rankByRelevance`). Small models choose better and answer faster from a short list. Groq still sees the whole safe menu.
- **Structured output for Ollama:** Ollama must return `{"itemIds": [...]}` (JSON schema), because the 1B model's free text is unreliable; the reply sentence is built from the verified items.
- **Replies follow the customer's language:** English questions get English answers, Turkish questions get Turkish answers. Prices are in TRY.
- **Conservative allergy detection:** an allergen keyword only counts with an allergy cue ("allergic", "alerji", "-free", ...); negations ("not allergic") are still treated as allergies, because over-filtering is the safe failure.
- **Allergen names are not repeated in replies:** the prompt asks the model to say "your allergen selection", so safe natural replies pass `ReplySafetyGuard`.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `password authentication failed for user "smartcafe"` | Another PostgreSQL on your computer uses port 5432 | Stop it (macOS installer: `sudo launchctl unload /Library/LaunchDaemons/postgresql-18.plist`; Homebrew: `brew services stop postgresql`) |
| `failed to connect to the docker API` / `Cannot connect to the Docker daemon` | Docker Desktop is not running | Open Docker Desktop and wait for the whale icon |
| Integration tests fail with `Failed to load ApplicationContext` | Database container is not running | `docker compose up -d`, wait for `healthy` |
| `smartcafe-ollama` fails: port 11434 already allocated | Native Ollama is running | `brew services stop ollama` or skip the `ollama` profile |
| Answers always come from `rule-based` | No Groq key and no Ollama | Set `GROQ_API_KEY` and/or start Ollama |
| `Cloud LLM HTTP 429` in the logs | Groq free-tier rate limit | Wait; the chain falls back automatically |

## Tests

| Test class | What it covers |
|---|---|
| `FallbackLlmClientTest` | Groq → Ollama → rule-based fallback, unsafe ID removal, unsafe text replacement, Ollama shortlist |
| `ReplySafetyGuardTest` | Unsafe item names / allergen words in replies, PEANUTS vs TREE_NUTS, plant milks |
| `AllergenMentionDetectorTest` | Allergies written in English/Turkish chat messages |
| `MenuContextBuilderTest` | Menu context content, size labels, allergen-filtered add-ons |
| `LlmResponseParserTest` | Parsing messy LLM output (think blocks, code fences, string IDs) |
| `SmartCafeIntegrationTest` | End-to-end AI endpoint with allergen filters and chat history |
