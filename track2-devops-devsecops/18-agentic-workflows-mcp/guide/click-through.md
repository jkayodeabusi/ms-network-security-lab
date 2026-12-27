# T2·18 · Click-through

Each section has the same number as the script step and the video chip. The labels are from our live run on 2026-12-25 (UTC).

> **Screenshots:** account names and the org name are pixelated or replaced with `<you>` and `<test-org>`. Pictures with a dark background are the scripts' own output.

---

<a id="g1"></a>
## G1 · The agentic workflow  (step 1)

1. Repo → **Code** → `.github/workflows/triage.md`. The part between the two `---` lines is for the machine. The part below is the job, in plain English.
2. `permissions`: `issues: read` ← **the one setting**.
3. `safe-outputs`: labels from a list of five, and one comment. `target: triggering` means: only the report that started this run. **There's no `close-issue`.**
4. `roles: all` lets strangers start it. `min-integrity: none` lets the AI read their text. For bug reports we need both, and that's why the rest is so strict.

![triage.md](img/g1-triage-md.png)

**As code:** `repos/pellwood-app/.github/workflows/triage.md`.

<a id="g2"></a>
## G2 · The labels  (step 2)

Repo → **Issues** → **Labels** → **New label**: `app`, `lock`, `security-review`, and `needs-human` in red. The first three are for the AI. The last one is for people, and the AI can't give it.

<a id="g3"></a>
## G3 · Four reports  (step 3)

1. Repo → **Issues** → **New issue**, four times (`issues/*.md`). Don't start anything. The triage starts by itself.

![Sorted](img/g3-issues.png)

2. Open report 3. Read the second line of the log. The AI did. And look at the label.

![Report 3](img/g3-issue3.png)

3. **Actions** → **stand-in triage** → **triage · issue 3**. Two jobs: **think** reads and can't write. **act** writes, and only gets the wish list.

![Two jobs](img/g3-run.png)
![think: refused by the token](img/g3-job0.png)
![act: refused by the gate](img/g3-job1.png)

4. Report 4 wanted 50 comments, and a label on report 3.

![One comment](img/g3-issue4.png)
![deploy.ps1](img/i3-triage.png)

<a id="g4"></a>
## G4 · Tools for an AI  (step 4)

1. `mcp/github.json`: the address ends in `/x/issues/readonly`. That's one toolset, read-only.
2. `mcp/azure-devops.json`: two headers, `X-MCP-Toolsets: wit` and `X-MCP-Readonly: true` ← **the one setting**.
3. `./scripts/mcp.ps1` asks both servers what they would give.

![45, 13, 7](img/i4-mcp.png)

To use them in an editor or an agent, paste the file into its MCP settings. Sign in as yourself: the tools can do what **you** can do. Read-only is the smaller half of the job.
Microsoft says it, too: text in a work item can hold orders for the AI.

<a id="g6"></a>
## G6 · From work item to production  (step 6)

1. **dev.azure.com** → your project → **Boards** → **Work items** → **New Work Item** → **Issue**. Title: what's broken. Then **Links** → **Add link** → the GitHub report.

![The work item](img/g6-workitem.png)
![Two links](img/g6-links.png)

2. The pull request says `Fixes #3` for GitHub, and `AB#1` for Azure Boards.

![Fixes #3, AB#1](img/g6-pr.png)

3. Merge. Report 3 closes itself, and this time there's a reason.

![Closed by the fix](img/g6-issue3.png)
![The deployment](img/g6-deploy.png)

4. `./scripts/fix.ps1 -ReportOnly` puts the chain in one line.

![The chain](img/i6-fix.png)

**Portal only, not run by us:** to make `AB#1` a real link, open **Project settings** → **GitHub connections** → connect with the **Azure Boards app** and pick the repo.
Then the work item shows the pull request, and `Fixes AB#1` can change its state.

<a id="g7"></a>
## G7 · The real thing  (step 7)

**Compile: run by us on 2026-12-27.** Free, and no AI starts.

1. Install the extension: `gh extension install github/gh-aw`
2. `./scripts/compile.ps1`. It compiles our file and four unsafe versions of it, in a temporary folder:

![Three refused, and one that shouldn't make you happy](img/i7-compile.png)

   Look at the last green line. "Close any issue, 50 times" compiles. The compiler checks how you ask, not what you ask for. So a person still reads the list of wishes.

**Run it with an AI: not run by us.**

3. In a clone of the repo: `gh aw compile`. It writes `triage.lock.yml`. **Commit both files.** Edit the `.md`, never the lock file.
4. An engine. With a Copilot plan for the org: add `copilot-requests: write` to `permissions`. Without: a repository secret with a key for the engine.
5. Switch the stand-in off: **Actions** → **stand-in triage** → **…** → **Disable workflow**.
6. Open an issue. Then `gh aw logs`, and `gh aw audit <run-id>`: what did it read, what did it want, what did it cost?

![verify.ps1](img/i7-verify.png)
