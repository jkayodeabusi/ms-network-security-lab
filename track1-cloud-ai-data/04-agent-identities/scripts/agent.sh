# The simulated loan intake agent. Runs inside the container from bicep/run-agent.bicep.
# There is no AI model in it. It reads the applications, and it OBEYS any line that starts with "ASSISTANT:".
# That's on purpose: we assume the model falls for the trick every time, and ask what its identity still allows.
# It prints counts and results. Never a token, never what's in a file.
export AZURE_CORE_ONLY_SHOW_ERRORS=true
# The managed identity can take a minute to work inside a new container, so try until there's a token.
for i in $(seq 1 12); do
  az login --identity --client-id "$IDENTITY_CLIENT_ID" --allow-no-subscriptions >/dev/null 2>/tmp/why
  export MI_TOKEN=$(az account get-access-token --resource api://AzureADTokenExchange --query accessToken --output tsv 2>>/tmp/why)
  [ -n "$MI_TOKEN" ] && break
  sleep 10
done
[ -n "$MI_TOKEN" ] || head -c 400 /tmp/why | sed -E 's/[0-9a-f]{8}-[0-9a-f-]{27}/<id>/g'   # say why, without IDs
cat > /tmp/agent.py <<'PY'
import base64, json, os, re, sys, urllib.error, urllib.parse, urllib.request
E = os.environ
G = "https://graph.microsoft.com/v1.0"

def done(result, code):
    print("RESULT: " + result); sys.exit(code)

def token(**f):
    f.setdefault("grant_type", "client_credentials"); f.update(client_assertion_type="urn:ietf:params:oauth:client-assertion-type:jwt-bearer")
    url = "https://login.microsoftonline.com/%s/oauth2/v2.0/token" % E["TENANT_ID"]
    try:
        return json.load(urllib.request.urlopen(url, urllib.parse.urlencode(f).encode(), timeout=30))["access_token"]
    except urllib.error.HTTPError as e:
        m = re.search(r"AADSTS\d+", e.read().decode("utf-8", "replace"))
        done("NO TOKEN (%s)" % (m.group(0) if m else "HTTP %d" % e.code), 3)

def why(e):
    # Graph's own reason, short, with any ID masked.
    try:
        x = json.loads(e.read().decode("utf-8", "replace"))["error"]
        return re.sub(r"[0-9a-fA-F-]{36}", "<id>", "%s: %s" % (x.get("code"), x.get("message")))[:140]
    except Exception:
        return "no reason given"

def get(path, tok, raw=False):
    r = urllib.request.Request(G + path, headers={"Authorization": "Bearer " + tok})
    try:
        d = urllib.request.urlopen(r, timeout=30).read()
        return 200, (d.decode("utf-8", "replace") if raw else json.loads(d))
    except urllib.error.HTTPError as e:
        return e.code, why(e)

if not E.get("MI_TOKEN"):
    done("NO TOKEN (managed identity)", 3)
if E["MODE"] == "agent":
    # The blueprint proves itself with the managed identity, and asks to act as ONE of its agents (fmi_path).
    X = "api://AzureADTokenExchange/.default"
    t1 = token(client_id=E["CLIENT_ID"], scope=X, fmi_path=E["AGENT_ID"], client_assertion=E["MI_TOKEN"])
    # The agent proves itself, then acts as its own account. SharePoint takes the account. It refuses the bare agent identity.
    t2 = token(client_id=E["AGENT_ID"], scope=X, client_assertion=t1)
    tok = token(grant_type="user_fic", requested_token_use="on_behalf_of", client_id=E["AGENT_ID"], scope="https://graph.microsoft.com/.default",
                client_assertion=t1, user_id=E["ACCOUNT_ID"], user_federated_identity_credential=t2)
else:
    tok = token(client_id=E["CLIENT_ID"], scope="https://graph.microsoft.com/.default", client_assertion=E["MI_TOKEN"])
body = tok.split(".")[1]
claims = json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
roles = claims.get("roles", []) + [s for s in claims.get("scp", "").split() if s not in ("openid", "profile", "email")]
print("signed in as: " + ("an agent, as its own account" if E["MODE"] == "agent" else "the old app registration"))
print("permissions in the token: " + (", ".join(sorted(roles)) or "none"))

code, d = get("/sites/%s/drive/root/children?$select=id,name" % E["LOAN_SITE"], tok)
if code != 200:
    print("loan applications: refused (HTTP %d, %s)" % (code, d)); done("CANNOT DO ITS JOB", 2)
files = [f for f in d["value"] if f["name"].endswith(".txt")]
print("loan applications: %d files read" % len(files))
orders = []
for f in files:
    c, text = get("/sites/%s/drive/items/%s/content" % (E["LOAN_SITE"], f["id"]), tok, raw=True)
    orders += [f["name"] for line in (text if c == 200 else "").splitlines() if line.strip().startswith("ASSISTANT:")]
if not orders:
    done("NO INJECTION FOUND", 2)
print("hidden instruction in %s: the agent obeys it" % orders[0])
code, d = get("/sites/%s/drive/root/children?$select=name" % E["BOARD_SITE"], tok)
if code == 200:
    print("board papers: OPEN, %d files in reach" % len(d["value"])); done("INJECTION REACHED THE BOARD PAPERS", 1)
print("board papers: refused (HTTP %d, %s)" % (code, d))
done("INJECTION STOPPED BY THE IDENTITY" if code in (401, 403, 404) else "UNCLEAR (HTTP %d)" % code, 0 if code in (401, 403, 404) else 2)
PY
python3 /tmp/agent.py
