import { describe, it, expect, beforeEach, afterEach, vi } from "vitest";
import { nowFor, TEST_CLOCK_COOKIE } from "../../lib/clock";

// A tb-test-now cookie with a fraction of a millisecond ("2505.747490712057")
// was served as "now"; placing an order wrote it into a bigint column, Postgres
// refused it and the API answered 500. Such a value now counts as no cookie,
// like any other value that is not a usable instant: the wall clock answers.

const WALL = Date.UTC(2026, 9, 8, 12, 0);
const withCookie = (value: string) => new Request("http://localhost:3000/api/v1/orders", { headers: { cookie: `${TEST_CLOCK_COOKIE}=${value}` } });

beforeEach(() => {
  vi.stubEnv("TICKETBAY_TEST_CLOCK", "1");
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(WALL);
});

afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllEnvs();
});

describe("nowFor: the test clock cookie", () => {
  it("ignores a fraction of a millisecond and answers with the wall clock", () => {
    for (const value of ["2505.747490712057", "1800000000000.5", "-0.1", "1e-109"]) {
      expect(nowFor(withCookie(value)), value).toBe(WALL);
    }
  });

  it("still serves a whole millisecond, written plainly or in exponent form", () => {
    expect(nowFor(withCookie("1800000000000"))).toBe(1_800_000_000_000);
    expect(nowFor(withCookie("1.8e12"))).toBe(1_800_000_000_000);
  });
});
