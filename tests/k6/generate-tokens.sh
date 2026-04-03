#!/bin/bash
# Generates HS256 JWTs for each tenant using the same secret as the API gateway.
# Requires: jwt-cli (https://github.com/mike-engel/jwt-cli) or python3 + PyJWT.
#
# Usage:
#   export JWT_SECRET="local-dev-secret-change-in-prod-2026"
#   source tests/k6/generate-tokens.sh
#   # TOKEN_TENANT_A, TOKEN_TENANT_B, TOKEN_TENANT_C are now set.

set -e

JWT_SECRET="${JWT_SECRET:-local-dev-secret-change-in-prod-2026}"

generate_token() {
  local TENANT_ID="$1"
  # Use python3 + PyJWT if available, else fall back to jwt CLI
  if command -v python3 &>/dev/null; then
    python3 - <<PYEOF
import jwt, time, sys
payload = {
    "sub": "${TENANT_ID}",
    "tenant_id": "${TENANT_ID}",
    "iat": int(time.time()),
    "exp": int(time.time()) + 86400 * 7,   # 7 days
}
token = jwt.encode(payload, "${JWT_SECRET}", algorithm="HS256")
print(token if isinstance(token, str) else token.decode())
PYEOF
  elif command -v jwt &>/dev/null; then
    jwt encode \
      --secret "${JWT_SECRET}" \
      --alg HS256 \
      --sub "${TENANT_ID}" \
      --payload "tenant_id=${TENANT_ID}" \
      --expiry "+7d"
  else
    echo "ERROR: need python3+PyJWT or jwt-cli to generate tokens" >&2
    exit 1
  fi
}

export TOKEN_TENANT_A=$(generate_token "tenant-a")
export TOKEN_TENANT_B=$(generate_token "tenant-b")
export TOKEN_TENANT_C=$(generate_token "tenant-c")

echo "Tokens generated:"
echo "  TOKEN_TENANT_A=${TOKEN_TENANT_A:0:40}..."
echo "  TOKEN_TENANT_B=${TOKEN_TENANT_B:0:40}..."
echo "  TOKEN_TENANT_C=${TOKEN_TENANT_C:0:40}..."
