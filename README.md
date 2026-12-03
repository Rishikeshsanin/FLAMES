# FLAMES 💗

A cinematic, cute, no-account FLAMES experience with one-by-one matched-letter strike animations, honest name variation explorer, and privacy-conscious optional feedback. Run locally with `npx serve .` or `python -m http.server 8000` and visit the root. See GitHub Actions for engine smoke tests.

> FLAMES is a nostalgic game, not a relationship prediction. The application does not have a public history page.

This project is separate from the private [FLAMES_testing](https://github.com/Rishikeshsanin/FLAMES_testing) QA suite.

## Central research API

The same-origin `/api/research` endpoint recalculates all results before calling only approved `flames.*` stored functions using the isolated PostgreSQL role `flames_public_submitter`. It never uses the shared Supabase Data API, a project-wide service-role key, or a browser-side database client.

**Required, not configured yet:** on the existing `flames-love-story` Vercel project, set **encrypted** `FLAMES_PUBLIC_DATABASE_URL` to the **actual** Supabase **transaction-pooler** URL from Project Hub → **Connect**. The custom-role username must be `flames_public_submitter.nowlwprtcnieihelqjoa`, and the application validates pooler port `6543`, database `postgres`, and TLS `sslmode=require`. Do **not** infer or guess the pooler hostname from the project's region or its direct database hostname.

The app uses a scoped login role `flames_public_submitter` with only the required read-free `EXECUTE` permissions for `flames.ingest_attempt` and `flames.record_feedback`. Public deletion is available only with the per-browser secret deletion token: the database verifies the hashed token for the specified session. Browser storage is used only to remember the deletion proof; users can also request erasure privately from the operator. Database credentials remain encrypted in Vercel; never paste them in source code or messages.

RLS denies direct table access. The start button follows a prominent, plain-language storage notice and explicitly submits both entered names and the calculation for testing; it does not silently record activity before the visitor starts the game. The privacy section describes private operator control and lawful removal requests rather than exposing a public delete button. Legacy submissions retain their original 30-day name and 90-day research expiry. Starting with the 2026-12-04 consent notice, research is optional: opted-in results, feedback and pseudonymous session IDs remain until deletion, while entered names and variations are saved long-term only with separate opt-in confirming both people's permission. Without results consent, the game still works but does not submit research data. Without names opt-in, names are used for server-side verification but are not stored. If the backend is unavailable, gameplay stays functional while the attempted submission is reported as unavailable. An appropriate privacy and legal review is required before unrestricted public promotion.

Use Node.js 22+. Run `npm run check`, `npm test`, and, with a local server on port 8765, `node test/browser-smoke.mjs`.
