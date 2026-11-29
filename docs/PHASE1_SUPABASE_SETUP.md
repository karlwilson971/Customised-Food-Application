# Phase 1 Live Multi-Device Setup (Supabase + Smart Kitchen Routing)

Follow these 4 quick steps (~2 minutes) to connect a **Customer iPhone** and a **Partner Kitchen iPhone/iPad** in real time over Supabase.

## 1. Create a Free Supabase Project
1. Go to https://supabase.com and click **New Project** (choose a region close to UAE, e.g., **Mumbai `ap-south-1`** or **Frankfurt `eu-central-1`**).
2. Wait ~60 seconds for Postgres to finish provisioning.

## 2. Run the Phase 1 SQL Schema
1. In your Supabase Dashboard, open **SQL Editor → New Query**.
2. Copy and paste the full contents of `backend/supabase_schema.sql` and click **Run**.
3. This creates:
   - `macroprep_snapshots` (live cross-device marketplace sync)
   - `meal_requests` (normalized AED orders with `routed_kitchen_ids`, `delivery_zone`, and 5-min `turn_expires_at`)
   - `partner_kitchens` (live `is_accepting_orders` online/paused toggle, UAE `delivery_zones`, certifications, and SLA metrics)
   - `analytics_events` (AI Ops telemetry stream)
   - Supabase Realtime publication enabled on `macroprep_snapshots` and `meal_requests`.

## 3. Copy Your Project URL & Anon Key
In Supabase Dashboard → **Project Settings → API**, copy:
- **Project URL** (e.g., `https://abcdefg.supabase.co`)
- **anon / public** key (`eyJhbGci...`)

## 4. Connect Both Devices in MacroPrep
1. **On the Kitchen iPhone / iPad**:
   - Log in as **Kitchen** on the Home Login Page.
   - Tap the **Sync** pill in the Kitchen header → select **Supabase (Postgres REST)** → paste your **Project URL** and **Anon Key** → tap **Test Live** → **Save & Sync**.
   - Toggle **Online • Receiving routed offers** ON.
2. **On the Customer iPhone**:
   - Log in as **Customer** → open **Goals & Saved** → tap **Cloud Sync** → enter the exact same **Project URL** and **Anon Key** → tap **Test Live** → **Save & Sync**.
3. **Test Live End-to-End**:
   - On the Customer iPhone, create a custom meal plan, choose a UAE Delivery Zone (e.g., **Downtown Dubai** or **Dubai Marina**), and tap **Submit**.
   - Within ~4 seconds (or immediately on pull-to-refresh), the new routed order appears on the Kitchen device with its **Relevance Match %** and live **5:00 countdown timer** — without logging either device out of its own role!
