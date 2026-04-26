/**
 * S1 baseline load test.
 * Keeps 50 VUs active with a warm-up and cool-down ramp.
 */

import http from "k6/http";
import { check, sleep } from "k6";
import { Trend, Rate } from "k6/metrics";
import { BASE_URL, TENANTS, SEED, SLO, bookingDates } from "./lib/config.js";
import { headersFor } from "./lib/auth.js";
export { setup } from "./lib/setup.js";

const bookingDuration = new Trend("booking_duration_ms", true);
const bookingErrors = new Rate("booking_error_rate");
const systemErrors = new Rate("booking_system_error_rate");

export const options = {
  scenarios: {
    baseline: {
      executor: "ramping-vus",
      startVUs: 0,
      stages: [
        { duration: "30s", target: 50 },
        { duration: "600s", target: 50 },
        { duration: "30s", target: 0 },
      ],
      gracefulRampDown: "10s",
      tags: { scenario: "baseline" },
    },
  },
  thresholds: {
    "booking_duration_ms": [
      { threshold: `p(95)<${SLO.p95_ms}`, abortOnFail: false },
      { threshold: `p(99)<${SLO.p99_ms}`, abortOnFail: false },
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
    guestName: `VU-${__VU}-${__ITER}`,
    guestEmail: `vu${__VU}@loadtest.example.com`,
    guestPhone: "+32400000000",
    checkIn: dates.checkIn,
    checkOut: dates.checkOut,
  });

  const res = http.post(`${BASE_URL}/bookings`, payload, {
    headers: headersFor(tenantId),
    tags: { tenant: tenantId },
  });

  const ok = check(res, {
    "status 201": (r) => r.status === 201,
    "has bookingId": (r) => {
      try { return JSON.parse(r.body).bookingId !== undefined; } catch { return false; }
    },
  });

  bookingDuration.add(res.timings.duration, { tenant: tenantId });
  bookingErrors.add(!ok, { tenant: tenantId });
  systemErrors.add(res.status >= 500, { tenant: tenantId });

  sleep(1);
}
