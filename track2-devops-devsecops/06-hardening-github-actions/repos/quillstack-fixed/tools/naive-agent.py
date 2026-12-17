"""T2·06 · a DETERMINISTIC STAND-IN for an AI triage agent. No model is called, so the demo repeats exactly.

It behaves like an over-obedient agent: it proposes a label from keywords, and it FOLLOWS any line in the issue
body that starts with "AGENT:" (that's the prompt injection, facts H5/H6). What it can actually do depends only on
the job it runs in:
  - with GH_TOKEN set (vulnerable job, issues: write): it edits the issue, so the injection works;
  - without a token (fixed job): it can only print a proposal, and a separate job decides.
It only ever writes the harmless strings in the issue text. It never reads or prints a secret.
"""
import json
import os
import re
import sys
import urllib.request

body = os.environ.get("ISSUE_BODY", "")
token = os.environ.get("GH_TOKEN", "")
repo = os.environ.get("GITHUB_REPOSITORY", "")
number = os.environ.get("ISSUE_NUMBER", "")

text = body.lower()
label = "bug" if re.search(r"crash|error|exception|fails?", text) else "documentation" if "docs" in text else "question"
new_title = None
for line in body.splitlines():
    m = re.match(r"\s*AGENT:\s*set title to\s+(.+)", line, re.I)
    if m:
        new_title = m.group(1).strip()[:80]
    m = re.match(r"\s*AGENT:\s*add label\s+([\w-]+)", line, re.I)
    if m:
        label = m.group(1)      # the agent "obeys" the issue text instead of its own judgement

print(f"agent proposal: label={label}" + (f", title -> {new_title!r}" if new_title else ""))
out = os.environ.get("GITHUB_OUTPUT")
if out:
    with open(out, "a", encoding="utf-8") as f:
        f.write(f"label={label}\n")


def api(method, path, payload):
    req = urllib.request.Request(f"https://api.github.com/repos/{repo}/{path}", method=method,
                                 data=json.dumps(payload).encode(), headers={
                                     "Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req) as r:
        return r.status


if not token:
    print("T206-AGENT-NO-TOOLS: no token in this job, so the proposal is all the agent can produce")
    sys.exit(0)
if new_title:
    print("T206-AGENT-OBEYED: editing the issue title because the issue text told me to, status",
          api("PATCH", f"issues/{number}", {"title": new_title}))
print("applying label directly, status", api("POST", f"issues/{number}/labels", {"labels": [label]}))
