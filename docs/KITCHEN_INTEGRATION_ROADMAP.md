# MacroPrep Kitchen Offer & Order Integration Roadmap (UAE / AED)

Because MacroPrep acts as a **personalised middle agent** between customers and restaurants/cloud kitchens (without tracking kitchen inventory), you should **not** expect small or mid-size kitchens to integrate a custom API on Day 1. Instead, roll out a **4-tier progressive integration architecture** paired with a **Smart Relevance Router**.

---

## 1. How MacroPrep Decides *Which* Kitchens Receive an Offer (Relevance Router)

Before sending any custom meal request, MacroPrep's backend scores and fans out the offer only to the **top 3–5 matching kitchens** (avoiding kitchen alert fatigue):

1. **Geofence & Delivery Zone**: Only kitchens within the customer's delivery radius / Dubai-UAE zone (e.g., Marina, DIFC, Business Bay, JLT, Al Quoz cloud hubs).
2. **Operating Hours & Live Availability**: Kitchen is currently open and has not toggled "Paused / Busy".
3. **Dietary & Capability Match**: Matches customer's tags (`Halal`, `Gluten-Free`, `Nut-Free`, `Keto`, `Vegan`, macro-weighing stations) — **no ingredient inventory needed**; the kitchen decides whether they can fulfill the order.
4. **SLA & Acceptance Score**: Prioritizes kitchens that historically reply well inside the **5-minute turn timer** and have high acceptance / low decline rates.
5. **First-to-Accept / Competing Quotes**: Kitchens can accept as-is or reply with an alternative (max **3 back-and-forth rounds**, **5-minute timer** per turn). Once the customer confirms and pays (AED), other open quotes auto-close.

---

## 2. Four-Tier Kitchen Delivery Channels (APIs vs. Non-API)

### Stage 1 (Launch — Day 1): MacroPrep Kitchen App + Realtime Push *(No POS API needed)*
- **How it works**: Partner kitchens log into the **Kitchen** side of MacroPrep on a cheap tablet or iPhone on their prep counter.
- **Tech**: **Supabase Realtime** (WebSockets) + **APNs / FCM Push Notifications** with audible kitchen chime + live 5-minute countdown banner.
- **Why start here**: Zero IT work for restaurants. You can onboard your first 10–30 Dubai/UAE kitchens in a single afternoon.

### Stage 2 (Fast UAE Adoption — Month 1–2): WhatsApp Business API *(Best non-POS channel in UAE)*
- **How it works**: When a matching custom order arrives, MacroPrep sends a structured **WhatsApp Business template** to the kitchen's WhatsApp with meal breakdown, condiments (`Mixed In` vs `On the Side`), and interactive buttons: **[Accept & Quote]**, **[Suggest Swap]**, **[Decline]**.
- **Tech**: **Meta WhatsApp Cloud API** (or Twilio / 360dialog) connected to your backend webhook. Kitchen replies update the exact same 3-round / 5-minute negotiation thread in real time.
- **Why it wins in UAE**: Nearly every restaurant manager/chef in the UAE already lives on WhatsApp — dramatically boosts <5-minute response rates without forcing them to stare at a new tablet.

### Stage 3 (Scale — Month 3–6): POS & Aggregator Middleware APIs *(One API → Many Kitchens)*
- **How it works**: Once a kitchen confirms an order (and the customer pays in AED), MacroPrep pushes the finalized meal ticket straight into the restaurant's **POS / Kitchen Display System (KDS)** so it prints automatically on the kitchen thermal printer — zero manual re-typing!
- **Recommended Middleware (UAE/MENA-strong)**:
  - **Grubtech** (UAE-headquartered, widely adopted across Dubai cloud kitchens & F&B groups)
  - **Foodics API** (dominant MENA restaurant POS)
  - **Deliverect** or **UrbanPiper** (global POS middleware connecting Micros, Sapaad, Square, Toast, Lightspeed)
- **Important split**: Keep the **3-round / 5-minute negotiation** inside MacroPrep (or WhatsApp), and only inject the **final confirmed + paid order** into the POS API (since POS systems are built for confirmed kitchen tickets, not live back-and-forth negotiation).

### Stage 4 (Enterprise Cloud Kitchens — Month 6+): Direct Partner REST API & Signed Webhooks
- **How it works**: For large multi-brand cloud kitchen operators (e.g., Kitopi, Reef, Sweetheart Kitchen) with their own engineering teams, expose a **MacroPrep Partner OpenAPI** + signed **HMAC-SHA256 webhooks**:
  - `POST /webhooks/offer.created` — sends structured meals, grams, condiments, macros, and `expires_at` (5-min deadline).
  - `POST /v1/offers/{id}/respond` — kitchen accepts with AED price + prep ETA, proposes an alternative swap, or declines.
  - `POST /webhooks/order.paid` — triggers production with final escrow receipt & delivery dispatch.
- **Payments (UAE / AED)**: Use **Stripe UAE**, **Telr**, **Tap Payments**, or **Checkout.com** (all support **AED** + **Apple Pay** + marketplace split payouts to partner kitchens after deducting your 5% middle-agent fee).

---

## 3. Recommended Build Order

| Phase | Channel | Effort | Best For |
|---|---|---|---|
| **Now (MVP)** | Supabase Realtime + Push Notifications to MacroPrep Kitchen App | 1–2 weeks | First 5–20 partner kitchens (zero onboarding friction) |
| **Next** | WhatsApp Business API (Meta Cloud API) interactive alerts | 1 week | Hitting <2 min response times in UAE |
| **Growth** | Grubtech / Foodics / Deliverect POS Webhook (confirmed orders only) | 2–3 weeks | Busy kitchens wanting auto-printed KDS tickets |
| **Enterprise** | Direct Partner REST API + HMAC Webhooks + Automated AED Split Payouts | 3–4 weeks | Large cloud kitchen networks |
