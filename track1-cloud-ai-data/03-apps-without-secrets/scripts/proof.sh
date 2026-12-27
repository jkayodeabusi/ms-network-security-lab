# Runs inside the proof container (bicep/modules/proof.bicep). No secret goes in, and no token comes out.
export AZURE_CORE_ONLY_SHOW_ERRORS=true
ok=0
say() { echo "$1  $2"; [ "$1" = PASS ] || ok=1; }

# 1. The managed identity signs in. Azure holds the credential; this script never sees one.
for i in 1 2 3 4 5; do az login --identity --client-id "$IDENTITY_CLIENT_ID" --allow-no-subscriptions >/dev/null 2>&1 && break; sleep 10; done
if az storage blob list --account-name "$STORAGE" --container-name payslips --auth-mode login --output none 2>/tmp/e; then
  say PASS "managed identity read the payslips container (no key, no secret)"
else say FAIL "managed identity could not read payslips: $(head -c 200 /tmp/e)"; fi

# 2. Swap the identity's token for the app's token (the federated credential).
T=$(az account get-access-token --resource api://AzureADTokenExchange --query accessToken --output tsv 2>/tmp/e)
[ -n "$T" ] || say FAIL "no exchange token: $(head -c 200 /tmp/e)"
az logout >/dev/null 2>&1

# 3. The same token must NOT work for another app (the simulated AI assistant).
if [ -n "$UNTRUSTED_APP_ID" ]; then
  if az login --service-principal --username "$UNTRUSTED_APP_ID" --tenant "$TENANT_ID" --federated-token "$T" --allow-no-subscriptions >/dev/null 2>/tmp/e; then
    say FAIL "another app accepted the token"
  else say PASS "another app can't use the same token ($(grep -o 'AADSTS[0-9]*' /tmp/e | head -1))"; fi
  az logout >/dev/null 2>&1
fi

if az login --service-principal --username "$APP_ID" --tenant "$TENANT_ID" --federated-token "$T" --allow-no-subscriptions >/dev/null 2>/tmp/e; then
  say PASS "payroll sync app signed in with a federated token (no secret)"
  if az rest --method get --url 'https://graph.microsoft.com/v1.0/users?$top=1&$select=id' --output none 2>/tmp/e; then
    say PASS "payroll sync app read users from Microsoft Graph"
  else say FAIL "Graph refused the app: $(head -c 200 /tmp/e)"; fi
  if az rest --method get --url 'https://graph.microsoft.com/v1.0/groups?$top=1&$select=id' --output none 2>/tmp/e; then
    say FAIL "the app can also read groups: it has more than User.Read.All"
  else say PASS "the app can't read groups: it holds User.Read.All and nothing else"; fi
else say FAIL "federated sign-in refused: $(grep -o 'AADSTS[0-9]*' /tmp/e | head -1)"; fi
unset T
[ $ok = 0 ] && echo "PROOF OK" || echo "PROOF FAILED"
exit $ok
