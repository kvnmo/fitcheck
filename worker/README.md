# fitcheck-hevy

A Cloudflare Worker that lets the app sign in to Hevy. Hevy's OAuth needs a
client secret, which cannot ship inside an app, so the Worker keeps the secret
and each user's Hevy tokens, and passes workout requests through.

The app only ever holds a session token for the Worker. Workouts are not stored
here; they pass through to the app.

## Deploy

1. `npm install`
2. `npx wrangler login`
3. `npx wrangler deploy` and note the URL it prints, for example
   `https://fitcheck-hevy.<account>.workers.dev`.
4. Create an OAuth app at Hevy (developer settings) with
   - scopes `read-workout` and `read-exercise`
   - redirect URI `<worker URL>/oauth/callback`
   - webhook URL `<worker URL>/hevy-webhook`
5. Give the Worker the app's credentials. Each command prompts for the value,
   so it never lands in a file or shell history:
   - `npx wrangler secret put HEVY_CLIENT_ID`
   - `npx wrangler secret put HEVY_CLIENT_SECRET`
6. Put the Worker URL in `workerAddress` in `fitcheck/HevyStore.swift`.

## Routes

| Route | Purpose |
| --- | --- |
| `GET /oauth/start?challenge=` | Sends the sign-in sheet to Hevy. |
| `GET /oauth/callback` | Hevy returns here; redirects to `fitcheck://hevy?grant=` |
| `POST /session` | Trades the grant and the app's verifier for a session token. |
| `DELETE /session` | Disconnect: deletes the stored Hevy tokens. |
| `GET /hevy/me` | The connected Hevy username. |
| `GET /hevy/workouts/events?since=&page=` | Workouts changed since a time. |
| `POST /hevy-webhook` | Checks Hevy's signature and answers 200. Nothing is pushed to the app yet. |

## Limits

- A session nobody has used for 90 days is deleted along with its Hevy tokens;
  the app then asks the user to connect again.
- Each caller address gets 30 requests a minute on the sign-in routes and 180
  on the session routes (`wrangler.toml`). Over that the answer is 429. The
  webhook is exempt. Refused requests still count toward the Workers plan's
  daily request quota; only a rate limiting rule on a custom domain stops them
  earlier.

## Run locally

Create `.dev.vars` (git-ignored) with `HEVY_CLIENT_ID` and `HEVY_CLIENT_SECRET`,
then `npm run dev` and launch a debug build of the app with
`-hevyWorker http://127.0.0.1:8787`. `HEVY_AUTHORIZE_URL`, `HEVY_TOKEN_URL` and
`HEVY_API_URL` can point the Worker at a stand-in for Hevy, and
`SESSION_IDLE_MS` shortens the 90 days; leave them unset in production.
