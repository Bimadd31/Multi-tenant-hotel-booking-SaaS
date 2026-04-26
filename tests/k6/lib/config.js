// Shared config for k6 load tests.
// Override BASE_URL with: k6 run -e BASE_URL=http://... script.js

export const BASE_URL = __ENV.BASE_URL || "http://localhost:8080";

// Tenant IDs from seed data.
export const TENANTS = ["tenant-a", "tenant-b", "tenant-c"];

// Room UUIDs per tenant from seed_rooms.sql.
export const SEED = {
  "tenant-a": {
    rooms: [
      "a1000001-0000-0000-0000-000000000000",
      "a1000002-0000-0000-0000-000000000000",
      "a1000003-0000-0000-0000-000000000000",
      "a1000004-0000-0000-0000-000000000000",
      "a1000005-0000-0000-0000-000000000000",
      "a1000006-0000-0000-0000-000000000000",
      "a1000007-0000-0000-0000-000000000000",
      "a1000008-0000-0000-0000-000000000000",
      "a1000009-0000-0000-0000-000000000000",
      "a100000a-0000-0000-0000-000000000000",
    ],
  },
  "tenant-b": {
    rooms: [
      "b1000001-0000-0000-0000-000000000000",
      "b1000002-0000-0000-0000-000000000000",
      "b1000003-0000-0000-0000-000000000000",
      "b1000004-0000-0000-0000-000000000000",
      "b1000005-0000-0000-0000-000000000000",
      "b1000006-0000-0000-0000-000000000000",
      "b1000007-0000-0000-0000-000000000000",
      "b1000008-0000-0000-0000-000000000000",
      "b1000009-0000-0000-0000-000000000000",
      "b100000a-0000-0000-0000-000000000000",
    ],
  },
  "tenant-c": {
    rooms: [
      "c1000001-0000-0000-0000-000000000000",
      "c1000002-0000-0000-0000-000000000000",
      "c1000003-0000-0000-0000-000000000000",
      "c1000004-0000-0000-0000-000000000000",
      "c1000005-0000-0000-0000-000000000000",
      "c1000006-0000-0000-0000-000000000000",
      "c1000007-0000-0000-0000-000000000000",
      "c1000008-0000-0000-0000-000000000000",
      "c1000009-0000-0000-0000-000000000000",
      "c100000a-0000-0000-0000-000000000000",
    ],
  },
};

// SLO thresholds used by scenarios.
export const SLO = {
  p95_ms:          500,
  p99_ms:         1000,
  error_rate:      0.05,  // combined: includes expected payment declines (~3%)
  sys_error_rate:  0.01,  // 5xx only — actual system failures
};

/**
 * Returns a unique one-night date pair for a VU/iteration.
 */
export function bookingDates(vu, iter) {
  const offsetDays = vu * 10000 + iter;
  const checkIn = new Date(Date.UTC(2027, 0, 1) + offsetDays * 86400000);
  const checkOut = new Date(Date.UTC(2027, 0, 2) + offsetDays * 86400000);
  return {
    checkIn:  checkIn.toISOString().substring(0, 10),
    checkOut: checkOut.toISOString().substring(0, 10),
  };
}
