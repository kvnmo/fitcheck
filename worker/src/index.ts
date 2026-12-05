import { DurableObject } from "cloudflare:workers";

// The app cannot hold Hevy's client secret, so this Worker does the OAuth
// exchange, keeps each user's tokens, and passes workout reads through.
// Workouts are never stored here.

export interface Env {
  SESSIONS: DurableObjectNamespace<HevySession>;
  /** Per caller address: the routes anyone can call, then the ones that need a session. */
  OPEN_LIMIT: RateLimit;
  API_LIMIT: RateLimit;
  HEVY_CLIENT_ID: string;
  HEVY_CLIENT_SECRET: string;
  /** Where the app is sent after sign-in. Defaults to the app's own scheme. */
  APP_REDIRECT?: string;
  /** Only set in local tests, to point at a stand-in for Hevy. */
  HEVY_AUTHORIZE_URL?: string;
  HEVY_TOKEN_URL?: string;
  HEVY_API_URL?: string;
  SESSION_IDLE_MS?: string;
}

const HEVY_AUTHORIZE = "https://hevy.com/oauth/authorize";
const HEVY_TOKEN = "https://hevy.com/api/token";
const HEVY_API = "https://api.hevyapp.com";
const STATE_LIFETIME_MS = 10 * 60 * 1000;
const GRANT_LIFETIME_MS = 5 * 60 * 1000;
/// A session nobody has used for this long is deleted, tokens and all. The app
/// syncs whenever it opens, so only an abandoned install gets this far.
const SESSION_IDLE_MS = 90 * 24 * 60 * 60 * 1000;
/// How often a session in use has its last-used time written down.
const TOUCH_EVERY_MS = 24 * 60 * 60 * 1000;

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    const route = `${request.method} ${url.pathname}`;
    try {
      // Set with `wrangler secret put`; without them nothing here can work.
      if (!env.HEVY_CLIENT_ID || !env.HEVY_CLIENT_SECRET) throw new HttpError(503, "not_configured");
      // Hevy's webhook is exempt: every user's calls come from Hevy's own addresses, and it is signed.
      if (route !== "POST /hevy-webhook") {
        const limiter = url.pathname.startsWith("/hevy/") || route === "DELETE /session" ? env.API_LIMIT : env.OPEN_LIMIT;
        const caller = request.headers.get("cf-connecting-ip") ?? "unknown";
        if (!(await limiter.limit({ key: caller })).success) {
          return new Response(JSON.stringify({ error: "rate_limited" }), {
            status: 429,
            headers: { "content-type": "application/json", "retry-after": "60" },
          });
        }
      }
      switch (route) {
        case "GET /oauth/start":
          return await startSignIn(url, env);
        case "GET /oauth/callback":
          return await finishSignIn(url, env);
        case "POST /session":
          return await redeemGrant(request, env);
        case "DELETE /session":
          return await withSession(request, env, async (session, secret) => {
            await session.disconnect(secret);
            return new Response(null, { status: 204 });
          });
        case "GET /hevy/me":
          return await withSession(request, env, async (session, secret) => json(await session.profile(secret)));
        case "GET /hevy/workouts/events":
          return await withSession(request, env, async (session, secret) => {
            const query = new URLSearchParams({
              page: String(positiveInt(url.searchParams.get("page"), 1)),
              pageSize: "10",
              since: url.searchParams.get("since") ?? "1970-01-01T00:00:00Z",
            });
            const result = await session.get(secret, `/v1/workouts/events?${query}`);
            return new Response(result.body, {
              status: result.status,
              headers: { "content-type": "application/json" },
            });
          });
        case "POST /hevy-webhook":
          return await receiveWebhook(request, env);
        default:
          return json({ error: "not_found" }, 404);
      }
    } catch (error) {
      if (error instanceof HttpError) return json({ error: error.code }, error.status);
      console.error("unhandled", error instanceof Error ? error.message : String(error));
      return json({ error: "server_error" }, 500);
    }
  },
} satisfies ExportedHandler<Env>;

// MARK: Sign-in

/// The app opens this in a web sign-in sheet. `challenge` is the SHA-256 of a
/// secret only the app knows, so a sign-in can only be finished by the app
/// that began it.
async function startSignIn(url: URL, env: Env): Promise<Response> {
  const challenge = url.searchParams.get("challenge") ?? "";
  if (!/^[A-Za-z0-9_-]{43}$/.test(challenge)) throw new HttpError(400, "bad_challenge");

  const payload = `${challenge}.${Date.now()}`;
  const state = `${payload}.${await hmacHex(env.HEVY_CLIENT_SECRET, `state:${payload}`)}`;
  const authorize = new URL(env.HEVY_AUTHORIZE_URL ?? HEVY_AUTHORIZE);
  authorize.searchParams.set("client_id", env.HEVY_CLIENT_ID);
  authorize.searchParams.set("redirect_uri", `${url.origin}/oauth/callback`);
  authorize.searchParams.set("state", state);
  return Response.redirect(authorize.toString(), 302);
}

async function finishSignIn(url: URL, env: Env): Promise<Response> {
  const app = env.APP_REDIRECT ?? "fitcheck://hevy";
  const back = (params: Record<string, string>) =>
    new Response(null, { status: 302, headers: { location: `${app}?${new URLSearchParams(params)}` } });

  if (url.searchParams.get("error")) return back({ error: "access_denied" });

  const [challenge, issued, signature] = (url.searchParams.get("state") ?? "").split(".");
  const code = url.searchParams.get("code");
  if (!challenge || !issued || !signature || !code) return back({ error: "bad_request" });
  const expected = await hmacHex(env.HEVY_CLIENT_SECRET, `state:${challenge}.${issued}`);
  if (!sameString(signature, expected) || Date.now() - Number(issued) > STATE_LIFETIME_MS) {
    return back({ error: "expired" });
  }

  const response = await fetch(env.HEVY_TOKEN_URL ?? HEVY_TOKEN, {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "authorization_code",
      code,
      client_id: env.HEVY_CLIENT_ID,
      client_secret: env.HEVY_CLIENT_SECRET,
    }),
  });
  if (!response.ok) {
    console.error("token exchange failed", response.status);
    return back({ error: "exchange_failed" });
  }
  const tokens = (await response.json()) as TokenResponse;

  const grant = randomToken();
  await env.SESSIONS.get(env.SESSIONS.idFromName(grant)).begin({
    challenge,
    accessToken: tokens.access_token,
    refreshToken: tokens.refresh_token,
    expiresAt: Date.now() + tokens.expires_in * 1000,
    userId: tokens.user_id ?? "",
    username: tokens.username ?? "",
  });
  return back({ grant });
}

/// The app trades the grant from the redirect, plus the secret behind its
/// challenge, for the session token it uses from then on.
async function redeemGrant(request: Request, env: Env): Promise<Response> {
  const body = (await request.json().catch(() => null)) as { grant?: unknown; verifier?: unknown } | null;
  const grant = typeof body?.grant === "string" ? body.grant : "";
  const verifier = typeof body?.verifier === "string" ? body.verifier : "";
  if (!isToken(grant) || verifier.length < 43 || verifier.length > 128) throw new HttpError(400, "bad_request");

  const secret = await env.SESSIONS.get(env.SESSIONS.idFromName(grant)).redeem(await sha256Base64Url(verifier));
  if (!secret) throw new HttpError(401, "invalid_grant");
  return json({ session: `${grant}.${secret}` });
}

async function withSession(
  request: Request,
  env: Env,
  handle: (session: DurableObjectStub<HevySession>, secret: string) => Promise<Response>,
): Promise<Response> {
  const [id, secret] = (request.headers.get("authorization") ?? "").replace(/^Bearer /, "").split(".");
  if (!isToken(id ?? "") || !isToken(secret ?? "")) throw new HttpError(401, "unauthorized");
  try {
    return await handle(env.SESSIONS.get(env.SESSIONS.idFromName(id)), secret);
  } catch (error) {
    // Errors thrown inside the Durable Object arrive here as plain Errors.
    if (error instanceof Error && error.message.includes("unauthorized")) throw new HttpError(401, "unauthorized");
    throw error;
  }
}

// MARK: Webhook

/// Hevy calls this when a connected user saves a workout. The app already
/// asks for changes whenever it opens, so for now this only proves the call
/// is genuine and acknowledges it. A push to the device would start here.
async function receiveWebhook(request: Request, env: Env): Promise<Response> {
  const raw = await request.text();
  const expected = `sha256=${await hmacHex(env.HEVY_CLIENT_SECRET, raw)}`;
  if (!sameString(request.headers.get("hevy-signature") ?? "", expected)) {
    return new Response("bad signature", { status: 401 });
  }
  return new Response("OK", { status: 200 });
}

// MARK: Session storage

interface TokenResponse {
  access_token: string;
  refresh_token: string;
  expires_in: number;
  user_id?: string;
  username?: string;
}

interface Stored {
  /// SHA-256 of the app's sign-in secret, until the grant is redeemed.
  challenge?: string;
  createdAt: number;
  /// Roughly when the app last used the session; see TOUCH_EVERY_MS.
  lastUsedAt?: number;
  /// SHA-256 of the session secret, once redeemed.
  secretHash?: string;
  accessToken: string;
  refreshToken: string;
  expiresAt: number;
  userId: string;
  username: string;
}

/// One per connected user. Hevy's refresh tokens work once, so every use of a
/// user's tokens goes through this single object and refreshes cannot overlap.
export class HevySession extends DurableObject<Env> {
  private refreshing?: Promise<Stored>;

  async begin(session: Omit<Stored, "createdAt" | "secretHash">): Promise<void> {
    await this.ctx.storage.put<Stored>("session", { ...session, createdAt: Date.now() });
    // Forget the tokens if the app never comes back for them.
    await this.ctx.storage.setAlarm(Date.now() + GRANT_LIFETIME_MS);
  }

  private get idleLimit(): number {
    return Number(this.env.SESSION_IDLE_MS) || SESSION_IDLE_MS;
  }

  /// Runs when a grant should have been redeemed, and later when a session may have gone idle.
  async alarm(): Promise<void> {
    const stored = await this.ctx.storage.get<Stored>("session");
    if (!stored) return;
    const idleSince = stored.lastUsedAt ?? stored.createdAt;
    if (!stored.secretHash || Date.now() - idleSince >= this.idleLimit) {
      await this.ctx.storage.deleteAll();
    } else {
      await this.ctx.storage.setAlarm(idleSince + this.idleLimit);
    }
  }

  /// Returns the session secret, or null if the grant is unknown, used or expired.
  async redeem(challenge: string): Promise<string | null> {
    const stored = await this.ctx.storage.get<Stored>("session");
    if (!stored?.challenge || stored.secretHash) return null;
    if (Date.now() - stored.createdAt > GRANT_LIFETIME_MS || !sameString(stored.challenge, challenge)) {
      await this.ctx.storage.deleteAll();
      return null;
    }
    const secret = randomToken();
    await this.ctx.storage.put<Stored>("session", {
      ...stored,
      challenge: undefined,
      secretHash: await sha256Base64Url(secret),
      lastUsedAt: Date.now(),
    });
    await this.ctx.storage.setAlarm(Date.now() + this.idleLimit);
    return secret;
  }

  async profile(secret: string): Promise<{ username: string }> {
    return { username: (await this.authorized(secret)).username };
  }

  async disconnect(secret: string): Promise<void> {
    await this.authorized(secret);
    await this.ctx.storage.deleteAll();
  }

  /// A GET against Hevy's API as this user.
  async get(secret: string, path: string): Promise<{ status: number; body: string }> {
    let stored = await this.authorized(secret);
    if (stored.expiresAt - Date.now() < 60_000) stored = await this.refresh(stored);
    let response = await this.call(path, stored);
    if (response.status === 401) {
      stored = await this.refresh(stored);
      response = await this.call(path, stored);
    }
    return { status: response.status, body: await response.text() };
  }

  private call(path: string, stored: Stored): Promise<Response> {
    return fetch(`${this.env.HEVY_API_URL ?? HEVY_API}${path}`, { headers: { authorization: `Bearer ${stored.accessToken}` } });
  }

  private async authorized(secret: string): Promise<Stored> {
    const stored = await this.ctx.storage.get<Stored>("session");
    if (!stored?.secretHash || !sameString(stored.secretHash, await sha256Base64Url(secret))) {
      throw new Error("unauthorized");
    }
    const now = Date.now();
    const idleSince = stored.lastUsedAt ?? stored.createdAt;
    if (now - idleSince >= this.idleLimit) {
      await this.ctx.storage.deleteAll();
      throw new Error("unauthorized");
    }
    if (now - idleSince < Math.min(TOUCH_EVERY_MS, this.idleLimit / 2)) return stored;
    // Read again before writing: a token refresh may have saved new tokens meanwhile.
    const latest = (await this.ctx.storage.get<Stored>("session")) ?? stored;
    const touched = { ...latest, lastUsedAt: now };
    await this.ctx.storage.put<Stored>("session", touched);
    await this.ctx.storage.setAlarm(now + this.idleLimit);
    return touched;
  }

  private refresh(stored: Stored): Promise<Stored> {
    this.refreshing ??= this.exchangeRefreshToken(stored).finally(() => {
      this.refreshing = undefined;
    });
    return this.refreshing;
  }

  private async exchangeRefreshToken(stored: Stored): Promise<Stored> {
    const response = await fetch(this.env.HEVY_TOKEN_URL ?? HEVY_TOKEN, {
      method: "POST",
      body: new URLSearchParams({
        grant_type: "refresh_token",
        refresh_token: stored.refreshToken,
        client_id: this.env.HEVY_CLIENT_ID,
        client_secret: this.env.HEVY_CLIENT_SECRET,
      }),
    });
    if (response.status === 400 || response.status === 401) {
      // The user removed the app in Hevy, or the token was lost: sign in again.
      await this.ctx.storage.deleteAll();
      throw new Error("unauthorized");
    }
    if (!response.ok) throw new Error(`refresh failed with ${response.status}`);
    const tokens = (await response.json()) as TokenResponse;
    const next: Stored = {
      ...stored,
      accessToken: tokens.access_token,
      refreshToken: tokens.refresh_token,
      expiresAt: Date.now() + tokens.expires_in * 1000,
    };
    // Saved before the new access token is used: the old refresh token is already dead.
    await this.ctx.storage.put<Stored>("session", next);
    return next;
  }
}

// MARK: Helpers

class HttpError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
  ) {
    super(code);
  }
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

function positiveInt(text: string | null, fallback: number): number {
  const value = Number.parseInt(text ?? "", 10);
  return Number.isFinite(value) && value >= 1 ? value : fallback;
}

function isToken(text: string): boolean {
  return /^[A-Za-z0-9_-]{43}$/.test(text);
}

/// 32 random bytes as 43 URL-safe characters.
function randomToken(): string {
  return base64Url(crypto.getRandomValues(new Uint8Array(32)));
}

function base64Url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replaceAll("=", "");
}

async function sha256Base64Url(text: string): Promise<string> {
  return base64Url(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text))));
}

async function hmacHex(key: string, message: string): Promise<string> {
  const encoder = new TextEncoder();
  const cryptoKey = await crypto.subtle.importKey("raw", encoder.encode(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const signature = new Uint8Array(await crypto.subtle.sign("HMAC", cryptoKey, encoder.encode(message)));
  return [...signature].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

/// Compares without stopping at the first difference.
function sameString(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let difference = 0;
  for (let index = 0; index < a.length; index++) difference |= a.charCodeAt(index) ^ b.charCodeAt(index);
  return difference === 0;
}
