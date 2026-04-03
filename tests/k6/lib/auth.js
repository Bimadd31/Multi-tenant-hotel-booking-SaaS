// JWT helpers for k6 tests.
// Tokens are read from env vars generated ahead of time.

const TOKEN_ENV_MAP = {
  "tenant-a": __ENV.TOKEN_TENANT_A,
  "tenant-b": __ENV.TOKEN_TENANT_B,
  "tenant-c": __ENV.TOKEN_TENANT_C,
};

/** Returns the JWT token for a tenant. */
export function tokenFor(tenantId) {
  const token = TOKEN_ENV_MAP[tenantId];
  if (!token) {
    throw new Error(
      `No token for tenant '${tenantId}'. ` +
      `Run tests/k6/generate-tokens.sh and export TOKEN_TENANT_${tenantId.toUpperCase().replace("-", "_")}.`
    );
  }
  return token;
}

/** Builds default request headers for a tenant. */
export function headersFor(tenantId) {
  return {
    "Authorization": `Bearer ${tokenFor(tenantId)}`,
    "Content-Type": "application/json",
  };
}
