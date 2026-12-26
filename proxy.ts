// Pages that need an account send signed-out visitors to /sign-in with the
// FULL path and query as `next` — so a deep link such as the cancel_event
// tool's /admin/events?cancel=… survives the sign-in. This only checks that a
// session cookie exists (fast, no database); the pages still verify the
// session and the role themselves. Requests to the REST API (/api/v1) only
// get their URL checked here; the routes do their own auth.
//
// It runs for every path: next.config.ts turns off Next's own trailing-slash
// redirect (it answers in plain text), so this file does it, and only a
// matcher that takes every path sees a trailing slash at all.
import { NextResponse, type NextRequest } from "next/server";
import { getSessionCookie } from "better-auth/cookies";

/** The pages that need an account. */
const SIGNED_IN = [/^\/admin(\/|$)/, /^\/orders(\/|$)/, /^\/settings(\/|$)/, /^\/events\/[^/]+\/checkout$/];

export function proxy(request: NextRequest) {
  // A plain URL: nextUrl hides a trailing slash, and puts it back on a redirect.
  const { pathname } = new URL(request.url);
  if (pathname.startsWith("/api/v1")) return apiPath(request);
  if (pathname !== "/" && pathname.endsWith("/")) return withoutTrailingSlash(request);
  if (!SIGNED_IN.some((page) => page.test(pathname))) return NextResponse.next();
  if (getSessionCookie(request)) return NextResponse.next();
  const { search } = request.nextUrl;
  const signIn = new URL("/sign-in", request.url);
  signIn.searchParams.set("next", pathname + search);
  return NextResponse.redirect(signIn);
}

/** The methods an app route can answer; Next answers any other with an empty 400. */
const HTTP_METHODS = ["GET", "HEAD", "OPTIONS", "POST", "PUT", "DELETE", "PATCH"];

/**
 * The REST API answers in JSON, even for a path that is not valid
 * percent-encoding ("/api/v1/events/%E0%A4%A"): Next.js would fail to decode
 * it into route params and answer a plain-text 500 before any route runs.
 * Same for a method no route can export (PROPFIND, PURGE…). A trailing slash
 * ("/api/v1/events/") is served like the path without it.
 */
function apiPath(request: NextRequest) {
  try {
    decodeURIComponent(new URL(request.url).pathname);
  } catch {
    return NextResponse.json({ error: "The URL is not valid percent-encoding." }, { status: 400 });
  }
  if (!HTTP_METHODS.includes(request.method)) {
    return NextResponse.json({ error: `${request.method} is not a method this API answers. Send OPTIONS to see what an endpoint allows.` }, { status: 400 });
  }
  return NextResponse.next();
}

/** The redirect Next would send for a page: the same path without the trailing slash, query kept. */
function withoutTrailingSlash(request: NextRequest) {
  const url = new URL(request.url);
  url.pathname = url.pathname.replace(/\/+$/, "");
  return NextResponse.redirect(url, 308);
}

export const config = {
  // Every path but Next's own assets (/_next/…).
  matcher: ["/((?!_next/).*)"],
};
