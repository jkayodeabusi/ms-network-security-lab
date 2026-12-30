# T1·18 · Click-through guide

Same end state as the scripts, step for step. Each step names its matching code. When you're done, run `scripts/verify.ps1`.

> **Run in a dev or trial tenant.** DLP applies tenant-wide and can take up to 24 h.
> **Screenshots are pending.** Steps 1 to 3 and 7 ran live from the scripts on 2026-12-30, in simulation. The portal paths come from Microsoft Learn, checked on 2026-12-29. The shot list is at
> the end.

**Before you start:** Microsoft 365 E5 (or a trial; Office 365 E5 doesn't list Endpoint DLP), the Compliance Administrator and Exchange
Administrator roles, one pilot user, and one
Windows 10 or 11 test laptop. Don't use your own work machine: Step 4 changes what it lets you do.

## Step 1 · Teach Purview what a formulation looks like

*Code: `deploy.ps1`, Step 1, and `sit-rulepack.xml`*

**Where it lives:** Purview portal (purview.microsoft.com) > **Information Protection** > **Classifiers** > **Sensitive info types**.

1. **Create sensitive info type**. Name: `T1-18 Formulation code`.
2. Add a pattern. Primary element: **Regular expression**, `\bBKF-\d{4}-[A-Z]{2}\b`. Confidence: **High**.
3. Create it. Open it, press **Test**, and upload `samples/recipe-book.txt`. It should find 6.

A plain pattern is a deliberate choice. Exact data match and trainable classifiers don't trigger when someone pastes into a browser.

## Step 2 · One policy for mail, files and chat

*Code: `deploy.ps1`, Step 2*

**Where it lives:** Purview portal > **Data loss prevention** > **Policies**.

1. **Create policy** > **Custom** > **Custom policy**. Name: `T1-18 Mail, files and chat`.
2. Locations: **Exchange email**, **SharePoint sites**, **OneDrive accounts**, **Teams chat and channel messages**. Everything else off.
3. Choose **Create or customize advanced DLP rules**. Stay here for Step 3.

## Step 3 · Two rules, in the right order

*Code: `deploy.ps1`, Step 3*

1. **Create rule**: `T1-18 Recipe book to outsiders`.
   - Conditions: content contains `T1-18 Formulation code`, **5 or more**; content is shared **with people outside my organization**.
   - Action: restrict access or encrypt the content > block **only people outside your organization**.
   - User notifications: on, with a policy tip. User overrides: **off**.
2. **Create rule**: `T1-18 One code to outsiders`. The same, with **1 or more**, and overrides **on**, with a **business justification**.
3. Check the order. The recipe book rule is priority 0.
4. Policy mode: **Run the policy in simulation mode**, and show policy tips. Submit.

Six codes match both rules. The most restrictive one wins, so there's no override.

## Step 4 · Laptops

*Code: `deploy.ps1`, Step 4 (the policy). The settings are portal only.*

1. **Onboard the test laptop** (portal only in this lab). Intune admin center > **Endpoint security** > **Endpoint detection and response** >
   **Create policy** > Windows. Package type: **Auto from connector**. Assign it to the test laptop only. Already in Defender for Endpoint?
   Then there's nothing to do.
2. Check it: Purview portal > **Settings** > **Device onboarding** > **Devices**.
3. **Look at the website group** (portal only). **Settings** > **Data Loss Prevention** > **Endpoint DLP settings** > **Browser and domain
   restrictions to sensitive data** > **Sensitive service domain groups**. *Generative AI Websites* is already there.
4. In the same section, add the browsers you don't manage to **Unallowed browsers** (portal only).
5. Create a policy, `T1-18 Devices`. Location: **Devices** only, for the pilot user only. One rule, `T1-18 Formulation leaves the laptop`:
   content contains `T1-18 Formulation code`, 1 or more. Action: **Audit or restrict activities on devices**:

   | Activity | Setting |
   |---|---|
   | Paste to supported browsers | **Block** for the group *Generative AI Websites* |
   | Manage protected files access from unallowed browsers and uploads to restricted cloud service domains | **Block** for the same group |
   | Copy to a removable USB device | **Block with override** |
   | Print | **Block with override** |

   For the first two: tick the activity, leave it on **Audit only**, then **Choose different restrictions for sensitive service domains** >
   **Add group** > *Generative AI Websites* > **Add** > Action: **Block** > **Save**.

   **Used `deploy.ps1`?** You still do those two rows here once, because PowerShell doesn't list Microsoft's ready-made group. After that,
   `deploy.ps1` reads the group's ID from the rule and keeps it.
6. **Just-in-time protection** (portal only). **Settings** > **Data loss prevention** > **Just-in-time protection**. Tick **Devices**. Fallback:
   **Allow users to complete actions**. It holds a file back until it has been checked. It doesn't cover paste.

## Step 5 · Move the old file policies

*Portal only. No matching code.*

Microsoft is retiring DLP file policies in Defender for Cloud Apps: SharePoint and OneDrive on **6 January 2027**, other apps on **30 April
2027**. Don't build new ones.

1. Defender portal (security.microsoft.com) > **Cloud apps** > **Policies** > **Policy management** > **All policies**.
2. If you have file policies, press **Migrate** on the banner. Check each one in the wizard before you create it. On 30 December
   2026 the Purview portal said this move is "temporarily unavailable" and pointed to Message Center post MC1449180. Check there first.
3. No file policies? Then Step 2 already does this job.

## Step 6 · The safe way to send it

*Code: `deploy.ps1`, Step 6*

0. Never customised this tenant? `(Get-OrganizationConfig).IsDehydrated` says `True`. You may need to run `Enable-OrganizationCustomization` once (in our run it wasn't enough by itself). It applies
   to the whole organisation, and Microsoft's page describes no way to undo it. Dev or trial tenant only.
1. The branded template is PowerShell only (Advanced Message Encryption):
   `New-OMEConfiguration -Identity "T1-18 Partner mail" -ExternalMailExpiryInDays 7`
2. Exchange admin center (admin.exchange.com) > **Mail flow** > **Rules** > **Add a rule** > **Create a new rule**. Name:
   `T1-18 Encrypt partner mail`.
   - If: the recipient's domain is your partner domain, **and** the subject includes `[Partner]`.
   - Do: apply Office 365 Message Encryption and rights protection, template **Encrypt**.
   - Do: apply custom branding to OME messages, template `T1-18 Partner mail`.
3. Mode: **Test without Policy Tips** first. **Enforce** when you're happy. New rules may start switched off, so check.

## Step 7 · Copilot

*Code: `deploy.ps1`, Step 7*

> Microsoft's page calls this preview (9 December 2026). If you can't see the action, it may not have reached your tenant.

1. New custom policy, `T1-18 Copilot prompts`. Location: **Microsoft Copilot, Copilot Chat, and Copilot Cowork** only, for the pilot user.
2. One rule, `T1-18 Formulation in a prompt`: content contains `T1-18 Formulation code`. Action: **Restrict Copilot from processing content** >
   **Processing prompts**.
3. While you're in the list, look for **Default DLP policy - Protect sensitive M365 Copilot interactions**. Microsoft made it, and it starts
   in simulation.

## Switch it on

Read the simulation results. Then run `deploy.ps1 -Enforce`, or set each policy to **Turn the policy on immediately**. Check with
`verify.ps1 -Enforced`.

## Shot list (pending)

`img/t1-18-step-01-type.png`, `step-01-test`, `step-02-locations`, `step-03-rule-recipe`, `step-03-rule-one`, `step-03-order`,
`step-03-tip-override`, `step-03-tip-block`, `step-04-intune`, `step-04-device-list`, `step-04-ai-group`, `step-04-browsers`, `step-04-rule`,
`step-04-paste-blocked`, `step-04-usb`, `step-04-jit`, `step-05-banner`, `step-06-rule`, `step-06-partner-inbox`, `step-07-rule`,
`step-07-copilot-refuses`, `simulation-results`, `alert`, `deploy-run`, `verify-run`, `break-it-paste-lands`, `break-it-verify`.
