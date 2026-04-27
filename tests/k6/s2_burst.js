/**
 * S2 burst test.
 * Ramps from 50 to 300 VUs, holds peak load, then ramps down.
 */

import http from "k6/http";
import { check, sleep } from "k6";
import { Trend, Rate, Counter } from "k6/metrics";
import { BASE_URL, TENANTS, SEED, SLO, bookingDates } from "./lib/config.js";
import { headersFor } from "./lib/auth.js";
export { setup } from "./lib/setup.js";

const bookingDuration = new Trend("booking_duration_ms", true);
const bookingErrors = new Rate("booking_error_rate");
const systemErrors = new Rate("booking_system_error_rate");
const bookingCount = new Counter("bookings_total");

export const options = {
  scenarios: {
    burst: {
      executor: "ramping-vus",
      startVUs: 50,
      stages: [
        { duration: "120s", target: 250 },
        { duration: "180s", target: 250 },
        { duration: "60s", target: 50 },
        { duration: "30s", target: 0 },
      ],
      gracefulRampDown: "15s",
      tags: { scenario: "burst" },
    },
  },
  thresholds: {
    "booking_duration_ms": [
      { threshold: "p(95)<1000", abortOnFail: false },
    ],
    "booking_error_rate": [
      { threshold: `rate<${SLO.error_rate}`, abortOnFail: false },
    ],
    "booking_system_error_rate": [
      { threshold: `rate<${SLO.sys_error_rate}`, abortOnFail: false },
    ],
    "http_req_failed": [
      { threshold: `rate<${SLO.error_rate}`, abortOnFail: false },
    ],
  },
};

function randomTenant() {
  return TENANTS[Math.floor(Math.random() * TENANTS.length)];
}

export default function () {
  const tenantId = randomTenant();
  const rooms = SEED[tenantId].rooms;
  const roomId = rooms[(__VU + __ITER) % rooms.length];
  const dates = bookingDates(__VU, __ITER);

  const payload = JSON.stringify({
    roomId: roomId,
    guestName: `Burst-VU${__VU}`,
    guestEmail: `burst${__VU}@loadtest.example.com`,
    guestPhone: "+32400000000",
    checkIn: dates.checkIn,
    checkOut: dates.checkOut,
  });

  const res = http.post(`${BASE_URL}/bookings`, payload, {
    headers: headersFor(tenantId),
    tags: { tenant: tenantId },
    timeout: "15s",
  });

  const ok = check(res, {
    "status 201": (r) => r.status === 201,
  });

  bookingDuration.add(res.timings.duration, { tenant: tenantId });
  bookingErrors.add(!ok, { tenant: tenantId });
  systemErrors.add(res.status >= 500, { tenant: tenantId });
  if (ok) bookingCount.add(1, { tenant: tenantId });
}
