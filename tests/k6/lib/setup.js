import http from "k6/http";
import { BASE_URL, TENANTS, SEED, bookingDates } from "./config.js";
import { headersFor } from "./auth.js";

/**
 * Issues one booking per tenant to prime the tenant config cache.
 * Call as: export { setup } from "./lib/setup.js";
 */
export function setup() {
  const dates = bookingDates(0, 0);
  for (const tenantId of TENANTS) {
    const payload = JSON.stringify({
      roomId: SEED[tenantId].rooms[0],
      guestName: "cache-prime",
      guestEmail: "prime@loadtest.example.com",
      guestPhone: "+32400000000",
      checkIn: dates.checkIn,
      checkOut: dates.checkOut,
    });
    const res = http.post(`${BASE_URL}/bookings`, payload, {
      headers: headersFor(tenantId),
      tags: { scenario: "prime" },
    });
    if (res.status === 201) {
      console.log(`[setup] cache prime ${tenantId}: OK`);
    } else {
      console.warn(`[setup] cache prime ${tenantId} failed: HTTP ${res.status} — ${res.body}`);
    }
  }
}
