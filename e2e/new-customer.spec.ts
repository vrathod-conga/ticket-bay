// A first-time visitor: no account yet. They create one from the sign-in
// page, book a single ticket, and find that order under My orders. The
// account is made here, through the real form, not by the seed.
import { test, expect } from "@playwright/test";
import { BOOKING_AT_MS, E2E_EVENTS, type E2EUser } from "./support/env";
import { bookThroughUI, setClock, submitSignUp, totalLine } from "./support/app";

test("a new customer signs up, books one ticket and sees it in My orders", async ({ page, context }) => {
  await setClock(context, BOOKING_AT_MS);
  // Not seeded: the email is new to the app. A retry gets its own, since the first attempt may have created this one.
  const customer: E2EUser = { name: "Nina New", email: `new-customer-${test.info().retry}@e2e.test` };

  // Signed out, My orders asks for an account; "Create an account" keeps the way back.
  await page.goto("/orders");
  await expect(page).toHaveURL(`/sign-in?next=${encodeURIComponent("/orders")}`);
  await page.getByRole("link", { name: "Create an account" }).click();
  await expect(page).toHaveURL(`/sign-up?next=${encodeURIComponent("/orders")}`);
  await submitSignUp(page, customer);
  await page.waitForURL("/orders");
  await page.waitForLoadState("networkidle");

  // Signed in straight away, with nothing booked yet.
  await expect(page.getByRole("heading", { name: "My orders" })).toBeVisible();
  await expect(page.getByRole("main")).toContainText(`0 orders for ${customer.email}`);
  await expect(page.getByText("No orders yet — find an event and book your first tickets.")).toBeVisible();

  await bookThroughUI(page, customer, E2E_EVENTS.newCustomer, "1");
  // 1 x €50.00, plus the 3% service fee (€1.50).
  await expect(page.getByText("1 ticket for Nina New.")).toBeVisible();
  await expect(totalLine(page)).toHaveText("Total paid €51.50");
  const orderNo = (await page.getByRole("heading", { level: 1 }).textContent())!.trim();
  expect(orderNo, "the order page is titled with the order number").toMatch(/^TB-\d{5}$/);

  await page.getByRole("banner").getByRole("link", { name: "My orders" }).click();
  await page.waitForURL("/orders");
  await expect(page.getByRole("main")).toContainText(`1 order for ${customer.email}`);
  const row = page.getByRole("row").filter({ hasText: "First Timers Night" });
  await expect(row).toHaveCount(1);
  await expect(row.getByRole("link", { name: orderNo })).toBeVisible();
  await expect(row.getByRole("cell").nth(3), "tickets").toHaveText("1");
  await expect(row.getByRole("cell").nth(4), "total").toHaveText("€51.50");
  await expect(row.getByRole("cell").nth(5), "status").toHaveText("Paid");
  await expect(page.getByText("No orders yet")).toHaveCount(0);
});
