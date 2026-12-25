# T1·04 · Click-through guide

Same end state as the scripts, step for step. Each step names its matching code. When you're done, run
`scripts/verify.ps1`: it reads the tenant back and prints PASS / FAIL / WARN / MANUAL per step, whichever path you took.

> **Run in a dev or trial tenant.** Portal labels move often. The paths come from Microsoft Learn, checked on 2026-12-25.
> **Run live on 2026-12-25.** Every picture comes from that run. Names and IDs are hidden.

**Before you start:** you are Global Administrator of the dev tenant and Owner of the test subscription. Run
`scripts/plant-before.ps1`. It makes two SharePoint sites with made-up files, the old loan intake agent with a key to every
site, and a builder who has left.

![plant-before.ps1 in the terminal](img/t1-04-step-00-plant.png)

![The sample application with the hidden line for the AI at the bottom](img/t1-04-step-00-hidden-line.png)

## Step 1 · Find the agents, and who answers for them

*Code: `scripts/find-agents.ps1`*

**Where it lives:** Entra admin center (entra.microsoft.com) > left menu **Entra ID** > **Agents** > **Agent identities**.

1. Open **Agent identities**. The two columns that matter aren't shown at first. Press **Choose Columns** and tick **Owners and
   Sponsors** and **Uses agent identity**. **Uses agent identity: No** means the agent is an older service principal, without the
   agent safeguards.

![The Columns panel with Owners and Sponsors and Uses agent identity ticked](img/t1-04-step-01-choose-columns.png)

2. The bank's old agent **isn't in this list**. It's a plain app, and Entra can't know it's really an agent. Go to
   **Entra ID > App registrations > All applications** and search for `T1-04 Loan intake`.
3. Open it. **Manage > Owners** is empty: the builder's account is gone.
4. Go to **Entra ID > Enterprise apps > T1-04 Loan intake agent (old app) > Security > Permissions**. There's the key:
   `Sites.ReadWrite.All`.

![The old app with Sites.ReadWrite.All](img/t1-04-step-01-old-permissions.png)

The script does both halves in one go. It guesses the second half from the app's name, so check the list with your teams.

![find-agents.ps1: HIGH, answers for it NOBODY](img/t1-04-step-01-find-agents.png)

> The Microsoft 365 admin center has a card called **Agents without owners**. On our run it said **0** while this old agent had no
> owner. A plain app isn't in that list either.

## Step 2 · Switch it off

*Code: `scripts/stop-agent.ps1 -Which Old`*

1. **Enterprise apps > T1-04 Loan intake agent (old app) > Manage > Properties**. Set **Enabled for users to sign-in?** to
   **No**. **Save**.

![The old app with Enabled for users to sign-in set to No](img/t1-04-step-02-old-switched-off.png)

2. For a real agent identity, the switch is in **Entra ID > Agents > Agent identities > (the agent) > Disable**.

It gets no new tokens. A token that's already out works until it expires. Our next run ended with `NO TOKEN (AADSTS7000112)`.

## Step 3 · People who answer for it

*Code: `deploy.ps1`, Step 3, and `bicep/main.bicep`*

**Where it lives:** Entra ID > **Groups** > **All groups**.

1. **New group**. Group type: **Microsoft 365**. Not Security: Entra doesn't accept a security group with assigned members
   as a sponsor.
2. Name: `T1-04 Agent sponsors`. Membership type: **Assigned**. Add at least **two** people. **Create**.

You connect the group to the agent in Step 4. To change a sponsor later: **Agents > Agent identities > (the agent) > Access >
Owners and sponsors > Add > Add sponsor**. Add the new one first, then remove the old one.

![The agent with the sponsor group under Owners and sponsors](img/t1-04-step-03-sponsor-group.png)

## Step 4 · The blueprint and the agent identity

*Code: `deploy.ps1`, Step 4*

**Where it lives:** Entra ID > Agents.

1. **Agent blueprints > New agent blueprint**. Name: `T1-04 Loan agents blueprint`. Next, **Owners & Sponsors**: you as the owner,
   the group from Step 3 as the sponsor. **Create**. The page says it also makes the blueprint's principal **and a first agent
   identity**.

![The New agent blueprint page](img/t1-04-step-04-new-blueprint.png)

2. Open the blueprint > **Credentials > Federated credentials**. Add one that trusts the managed identity `id-t104-agents`.
   Don't add a client secret.

![The blueprint with one federated credential and no secret](img/t1-04-step-04-blueprint-credentials.png)

3. For another agent: **Agent identities > New agent identity**. Name: `T1-04 Loan intake agent`. Pick **Create from template
   (blueprint)**, not **Start new**. Start new makes an agent without a shared blueprint. Sponsor: the group. **Create**.

![The New agent identity page with Start new and Create from template](img/t1-04-step-04-new-agent.png)


![The finished agent: active, a sponsor, a blueprint](img/t1-04-step-04-agent-overview.png)

> We built this step with the script and opened the two pages to read them. We didn't press **Create** in the portal.

The agent identity has no credential of its own. It signs in through the blueprint. So guard the blueprint: whoever can use
its credential can be every agent made from it.

## Step 5 · One small key

*Code: `deploy.ps1`, Step 5*

**Mostly code.** We found no portal page that opens one SharePoint site to one app.

**The surprise.** We first gave `Sites.Selected` to the agent identity itself. The token was right. The site was open to it.
SharePoint still said no, on every try: `HTTP 401 unauthenticated`. The same agent works when it uses **its own user account**.

![The agent identity on its own: refused at the loan applications too, HTTP 401](img/t1-04-step-05-agent-alone-401.png)

So the script does four things:

1. Makes an **agent's user account**. It has no password and no licence, and it's tied to this one agent.

![The account page: Agent’s user account, with an Agent ID](img/t1-04-step-05-account.png)

2. Puts that account in the **loan applications** group. In the portal: **Groups > T1-04 Loan applications > Members > Add members**.

![The loan applications group with the agent’s account in it](img/t1-04-step-05-loans-members.png)

3. Gives the agent `Sites.Selected`, only while it acts as that account. By itself, that opens nothing.

![Granted permissions, User consent tab: Sites.Selected, 1 user](img/t1-04-step-05-user-consent.png)

4. Opens the **loan applications** site to the agent, read only.

**Two locks, and both must open.** The group says where the account belongs. The site permission says where the agent may go, and that
it may only read. We tested that: we put the account in the **board papers** group by mistake, on
purpose. Four minutes later the agent still got a 403, and `verify.ps1` showed 1 FAIL.

![In the wrong group: still refused](img/t1-04-step-05-wrong-group.png)

> **Look at the account's other groups.** Ours was in one we never added: the company-wide team. A team like that takes in every new
> account, and an agent's account counts. `verify.ps1` prints a WARN for it.

![The account’s groups: loan applications, and a company-wide group](img/t1-04-step-05-account-groups.png)

Then try the big key. `verify.ps1 -TryBigKey` asks Entra to give the agent `Sites.ReadWrite.All`. The answer on our run:

> *"The specified app role cannot be granted to agent identities."*

## Step 6 · First shift

*Code: `deploy.ps1`, Step 6, or `run-agent.ps1 -Which New`*

The new agent reads the same three applications. One still has the hidden line, and the agent still obeys it. This time
SharePoint refuses the board papers.

![The old agent: the board papers are open](img/t1-04-step-06-old-run.png)

![The new agent: three applications read, the board papers refused with a 403](img/t1-04-step-06-first-shift.png)

The first run in a new container can end with `NO TOKEN (managed identity)`. Ours did, once. The script waits a minute and tries again.

Only then does the script take `Sites.ReadWrite.All` away from the old app. In the portal: **Enterprise apps > (the old app) >
Permissions**, the **...** menu next to the permission > **Revoke permission**.

**In the sign-in logs** you see the whole chain: the blueprint, the agent, then the agent's account. **Entra ID > Agents > Sign-in
logs**. The page showed a service error on our run, so this picture is the same log read through Microsoft Graph.

![Sign-in records: blueprint, agent identity, agent account](img/t1-04-step-06-sign-ins.png)

## Step 7 · A last day

**Portal only** (we found no documented call, 2026-12-25). Preview. No licence needed.

**Where it lives:** Entra ID > **Agents** > **Agent lifecycle policies (Preview)**. The longer way is **ID Governance > Lifecycle Workflows >
Lifecycle Policies > Agent ID (Preview)**.

1. Open **Default Agent Identity Inactivity Lifecycle Policy > Policy Configuration**.
2. Turn on **Enable policy**. Scope: **All Agent IDs**. If you have seasonal agents, use **All Agent IDs except selected**.
3. Add a **fallback recipient**, for agents with no sponsor or owner. **Save**. The page says whoever gets the email needs an
   Exchange licence.

![Enable policy is on, and the policy is saved](img/t1-04-step-07-policy-saved.png)

![The policy list: Enabled, All Agent IDs](img/t1-04-step-07-policy-list.png)

> We left the fallback recipient empty in the lab. We didn't wait 60 days either, so we haven't seen it switch an agent off.

An agent nobody uses: sponsors and owners hear at **60** days, it's switched off at **90**, and deleted at **455**. You can't change
the days. It **looks at use, not at sponsors**: a busy agent with nobody behind it carries on.

> This setting covers the whole tenant. Write down how it was before.

## Step 8 · Rules at the door (optional)

*Code: `deploy.ps1`, Step 8, with `EnableAgentCa = $true`*

> Microsoft lists **Agent 365 plus Entra ID P1, or Microsoft 365 E7**, for this.

**Where it lives:** Entra ID > **Conditional Access** > **Policies**.

1. **New policy**. Name: `T1-04 Block agents we have not approved`.
2. **Users, agents or workload identities > What does this policy apply to? > Agents**. Include: **All agent identities**. Exclude: the
   loan intake agent. Without the licence, **Agents** is greyed out:

![The policy target list with Agents greyed out](img/t1-04-step-08-agents-greyed-out.png)

3. **Target resources:** All resources. **Grant:** Block.
4. **Enable policy: Report-only**. **Create**. Read the sign-in logs for a few weeks before you turn it on.

It can't see an agent that uses an API key, because that agent never asks Entra for a token.

## Step 9 · The staff list, the house rules, and the reach

**Portal only.**

1. **Registry:** Microsoft 365 admin center (admin.microsoft.com) > **Agents > All agents > Registry**. Open the **Without owners**
   card.

![The agent registry with its cards](img/t1-04-step-09-registry.png)

2. **Settings:** **Agents > Settings**. Read who may use agents from outside your company, and who may share them.
   One of the rules there rejects old publish requests. **Agents > Tools** lists the tools agents can call. Look, don't change:
   these apply to the whole tenant.

![Agent settings in the Microsoft 365 admin center](img/t1-04-step-09-settings.png)

3. **Your sponsors' view:** myaccount.microsoft.com > **Manage agents**. A sponsor can press **Disable agent** there. They can't switch it
   back on.
4. **Blast radius:** Microsoft Defender (security.microsoft.com) > **Incidents** > an incident > select a node in the graph > **View blast
   radius**. It needs the Microsoft Sentinel data lake and graph, so we didn't run it.
5. **Access with an end date:** access packages can give an agent a group, an API permission or an Entra role that runs out. Same
   licence group as Step 8.

## Read it back

*Code: `scripts/verify.ps1 -TryBigKey`*

![verify.ps1: 18 PASS, 0 FAIL, 1 WARN, 3 MANUAL](img/t1-04-step-09-verify.png)

## Teardown

*Code: `scripts/teardown.ps1`*

The script deletes the agent's account, the agent identity, the blueprint and its principal, the old app, three groups with their
sites, the test users and the resource group. Microsoft Learn says the Entra admin center can't delete agents. The agent and
blueprint pages do show a **Delete** button now. We didn't press it, so we can't tell you what it leaves behind.

![Teardown read back: nothing left](img/t1-04-step-10-teardown-readback.png)

Step 7 stays as you left it. To put it back: same page, turn **Enable policy** off.
