# MacroPrep Phase 2 — Cloud Backend & Gemini AI Agent Deployment

## Option A: Connect Live Inside the Mobile App (Fastest)
1. Open the app and tap **`AI Ops`** in the top-right switcher.
2. Tap the **Tune / Cloud Config** icon in the AppBar.
3. Choose **Supabase (Postgres REST)** or **Firebase Firestore REST**, enter your project URL / ID & API key, and enter your **Gemini API Key** (`gemini-2.5-flash` or `gemini-2.5-pro`).
4. Tap **Save & Connect Phase 2 Config** — state syncs automatically with local offline fallback, and **Ask Ops Analytics Agent** switches live to Gemini!

## Option B: Pass Keys via `--dart-define`
```bash
flutter run \
  --dart-define=GEMINI_API_KEY=your_gemini_key \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your_anon_key
```

## Database Setup (Supabase)
Run [supabase_schema.sql](supabase_schema.sql) in your Supabase SQL Editor to create `macroprep_snapshots` and `analytics_events`.

## Optional Server-Side Agent Proxy (Cloud Run)
Deploy [gemini_ops_agent.py](gemini_ops_agent.py) to Google Cloud Run if you prefer keeping `GEMINI_API_KEY` server-side rather than on-device.
