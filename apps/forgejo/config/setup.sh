#!/bin/sh
# Init container: runs on every start, after the image's docker-setup.sh has
# written app.ini from the FORGEJO__* env. Idempotent.
set -eu
fj() { forgejo --config "$GITEA_APP_INI" "$@"; }

fj migrate

# `admin` is a reserved name in Forgejo.
if ! fj admin user list --admin | awk 'NR>1 {print $2}' | grep -qx breakglass; then
  fj admin user create --admin --username breakglass --email "$BREAKGLASS_EMAIL" \
    --password "$ADMIN_PASSWORD" --must-change-password=false
fi

# Who may log in is Pocket ID's call (the client's allowed groups); `admins`
# become site admins, re-synced every login.
set -- --name pocket-id --provider openidConnect \
  --key "$OIDC_CLIENT_ID" --secret "$OIDC_CLIENT_SECRET" \
  --auto-discover-url "$OIDC_DISCOVERY_URL" \
  --scopes openid --scopes email --scopes profile --scopes groups \
  --group-claim-name groups --admin-group admins --skip-local-2fa
id="$(fj admin auth list | awk '$2 == "pocket-id" {print $1}')"
if [ -n "$id" ]; then
  fj admin auth update-oauth --id "$id" "$@"
else
  fj admin auth add-oauth "$@"
fi
