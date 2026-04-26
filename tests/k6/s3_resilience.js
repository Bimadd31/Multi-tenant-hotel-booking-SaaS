/**
 * S3 resilience test.
 * Keeps a steady load while faults are injected externally.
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
    resilience: {
      executor: "constant-vus",
      vus: 50,
      duration: "600s",
      tags: { scenario: "resilience" },
    },
  },
  thresholds: {
    "booking_duration_ms": [
      { threshold: `p(95)<${SLO.p95_ms}`, abortOnFail: false },
    ],
    "booking_error_rate": [
      { threshold: "rate<0.1", abortOnFail: false },
    ],
    "booking_system_error_rate": [
      { threshold: `rate<${SLO.sys_error_rate}`, abortOnFail: false },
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
    guestName: `S3-VU${__VU}`,
    guestEmail: `s3vu${__VU}@loadtest.example.com`,
    guestPhone: "+32400000001",
    checkIn: dates.checkIn,
    checkOut: dates.checkOut,
  });

  const res = http.post(`${BASE_URL}/bookings`, payload, {
    headers: headersFor(tenantId),
    tags: { tenant: tenantId },
    timeout: "10s",
  });

  const ok = check(res, {
    "status 201": (r) => r.status === 201,
  });

  bookingDuration.add(res.timings.duration, { tenant: tenantId });
  bookingErrors.add(!ok, { tenant: tenantId });
  systemErrors.add(res.status >= 500, { tenant: tenantId });

  sleep(0.5);
}
