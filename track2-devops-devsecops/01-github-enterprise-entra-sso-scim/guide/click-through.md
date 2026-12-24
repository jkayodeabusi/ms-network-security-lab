# T2·01 · Click-through

Each section has the same number as the script step and the video chip. Labels were checked against GitHub's docs and
Microsoft Learn on 2026-12-24 (facts.md), **not yet against the live pages**. If a label differs, the **Where it lives**
line says which area to search.

> **Screenshots: pending.** This lab hasn't run in an enterprise yet, so there are none to show. They're captured on the
> first live run, before teardown, with names and IDs hidden.

| Step | File to come | Shows |
|---|---|---|
| 01 | `img/t2-01-step-01-audit.png` | audit-org.ps1 output with the gaps |
| 03 | `img/t2-01-step-03-oidc.png` · `…-provisioning.png` | Enable OIDC configuration; Entra provisioning job On |
| 04 | `img/t2-01-step-04-member-privileges.png` | org member privileges after the baseline |
| 05 | `img/t2-01-step-05-idp-group.png` | a team linked to an Entra group |
| 06 | `img/t2-01-step-06-stream.png` | Log streaming, endpoint verified |
| 07 | `img/t2-01-step-07-ai-controls.png` | AI controls: agents, models, MCP |
| 08 | `img/t2-01-step-08-recovery.png` | Save your recovery codes (codes hidden) |
| 09 | `img/t2-01-step-09-leaver.png` | leaver-audit.ps1 finding the disabled account |

---

<a id="g1"></a>
## G1 · See who's in  (step 1)

**Click path:** GitHub → your profile picture → **Organizations** → your test org → **People**.
Look at the role column and at usernames you can't match to a person. `audit-org.ps1` reads the same list, plus what a
member may do today.

<a id="g2"></a>
## G2 · Create the enterprise with managed users  (step 2)

**Where it lives:** the GitHub Enterprise Cloud trial form. You can't change the type afterwards (facts T1).
1. Start the Enterprise Cloud trial and choose **Enterprise with managed users**.
2. Open the emailed invite in a **private browser window** and set the setup user's password. You type it, never a script.
3. Turn on two-factor authentication for the setup user and store everything in the password vault.

<a id="g3"></a>
## G3 · Sign-in and provisioning with Entra  (step 3)

**A. OIDC sign-in.** Signed in to GitHub as `SHORTCODE_admin`:
1. Your enterprise → **Identity provider** (top of the page) → **Single sign-on configuration**.
2. Under **OIDC single sign-on**, select **Enable OIDC configuration** → **Save**.
3. Entra opens. Sign in as a Global Administrator, tick **Consent on behalf of your organization**, **Accept**.
4. Back on GitHub, **Download** the recovery codes (G8), then **Enable OIDC Authentication**.

**B. The SCIM token.** Still as the setup user: **Settings → Developer settings → Personal access tokens → Tokens
(classic)**. Scope `scim:enterprise`, no expiration (facts S6). Put it in the vault. It's shown once.

**C. Provisioning.** In the **Microsoft Entra admin center**, as a Cloud Application Administrator:
1. **Entra ID → Enterprise apps → GitHub Enterprise Managed User (OIDC) → Provisioning → + New configuration**.
2. Tenant URL `https://api.github.com/scim/v2/enterprises/<enterprise>`. You paste the token. **Test Connection → Create**.
3. **Properties**: notification email on, **accidental deletions prevention** on.
4. **Users and groups**: assign one pilot **group**. Nested groups are ignored.
5. **Provision on demand** for one person. Check they appear under your enterprise's **People**. Then start provisioning.

**Same thing as code:** there's no supported cmdlet that sets up GitHub's side. `entra-provisioning-status.ps1` reads
Entra's side back: assignment required, job active, state healthy, last successful cycle.

<a id="g4"></a>
## G4 · Member privileges  (step 4)

**Org level, any plan:** org → **Settings** → **Member privileges**. Base permissions **No permission**; repository
creation and forking as in `scripts/config.psd1`; **Save** in each block.

**Enterprise level (stronger, org owners can't undo it):** enterprise → **Policies** → **Member privileges**. Set the
same values. With managed users, also stop members creating repositories in their own accounts: that blocks forks there.

**Same thing as code:** `apply-baseline.ps1` (org level).

<a id="g5"></a>
## G5 · Teams and a custom role  (step 5, portal only)

1. Create the team at the enterprise (many orgs) or in the org (needed for CODEOWNERS, facts R1), and choose the
   **identity provider group** it follows.
2. Give the **team**, never a person, access to a repository.
3. Custom role: org → **Settings** → **Repository roles** → create one that inherits **Write** and adds a single permission.

<a id="g6"></a>
## G6 · Stream the audit log to Azure  (step 6)

1. Deploy `bicep/main.bicep` into a throwaway resource group. **It bills by the hour from here.**
2. **Azure portal → Event Hubs → the namespace → Event Hubs → github-audit → Shared access policies → github-send**.
   Copy **Connection string–primary key**. It's a secret: don't save it to a file.
3. **GitHub → enterprise → Settings → Audit log → Log streaming → Configure stream → Azure Event Hubs**.
4. Enter `github-audit` and the connection string → **Check endpoint** → **Save**.
5. Rename a test repo, then look at the event hub's **Incoming Messages** metric.

<a id="g7"></a>
## G7 · Copilot policies  (step 7, portal only)

Enterprise → **AI controls**. Decide here, not per org (facts C2):

| Sidebar | Policy | Larkfield's choice |
|---|---|---|
| Agents | Copilot in the cloud / cloud agent | off; on for one pilot team after T2·17 |
| Copilot | default availability of new features and models | disabled until reviewed |
| Copilot | models | an approved list; the rest off |
| MCP | MCP servers in Copilot | off until T2·18 |

<a id="g8"></a>
## G8 · Break-glass  (step 8, portal only)

Enterprise → **Identity provider** → **Single sign-on configuration** → **Save your recovery codes** → **Print**.
Store them somewhere that doesn't need Entra. Test: private window → sign in as the setup user → **Use a recovery code**.
That code is now used up; note it on the sheet.

<a id="g9"></a>
## G9 · The leaver audit  (step 9)

1. Make `state/roster.csv` with the columns in `tests/fixtures/roster.csv`: `github_login`, `upn`, `account_enabled`.
   **Entra admin center → Users → Download users** gives you the last two. The login column comes from your onboarding
   record, or from the SAML identity shown on each member's page.
2. Run `./scripts/leaver-audit.ps1`. Exit code 1 means someone needs removing.
3. `state/` is git-ignored because the roster holds real names. Keep it there.
