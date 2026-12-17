# T1·01 · Click-through guide: Phishing-Resistant Sign-In with Microsoft Entra Passkeys and Conditional Access

These steps reach **the same end state as `scripts/deploy.ps1`**. Each step names its matching code. Run
`scripts/verify.ps1` at the end, whichever path you took.

Portal paths are the Microsoft Entra admin center (entra.microsoft.com) and the Intune admin center (intune.microsoft.com)
as of December 2026. Menus move, so if a label differs, search the admin center for the step's setting name.

> **Dev or trial tenant only.** Every Conditional Access policy is created in **Report-only**. Turn policies **On**
> only after you've read the report-only results, and only once your own admin account has a passkey.
>
> **Security defaults block "On".** A new tenant has security defaults switched on, and the portal won't let you turn
> a Conditional Access policy On until you disable them (**Entra ID > Overview > Properties > Manage security
> defaults**). Report-only works either way. Disable security defaults only when your CA policies are ready to
> replace them, or the tenant is left with no MFA at all.

---

## Step 1 · Pilot users and groups
*Code: `scripts/deploy.ps1` Step 1 creates the users; `bicep/main.bicep` creates the groups.*

1. **Break-glass first.** If you don't have them yet, create two cloud-only emergency accounts on your
   `*.onmicrosoft.com` domain:
   - Give them Global Administrator.
   - Register a FIDO2 key on each, and store the keys apart.
   - Monitor their sign-ins.
2. Go to **Entra ID > Users > New user > Create new user**. Create `t101.claims1` and `t101.claims2`. Leave the password
   auto-generated and don't note it: these users will onboard with a Temporary Access Pass (Step 3).
3. Go to **Entra ID > Groups > New group**:
   - Security group **T1-01 Claims pilot**, with members t101.claims1 and t101.claims2.
   - Security group **T1-01 Break-glass (CA exclusion)**, with your emergency accounts as members.

![T1-01 Claims pilot group with its two test users](img/t1-01-step-01-pilot-group-members.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

## Step 2 · Passkeys for the pilot
*Code: `deploy.ps1` Step 2.*

1. Go to **Entra ID > Authentication methods > Policies > Passkey (FIDO2)**.
2. **Enable and Target:** set Enable to On, then **Add target > T1-01 Claims pilot**.
3. **Configure:** set Allow self-service set up to Yes.
4. **Design choice, tenant-wide, so it's not scripted:** the passkey profile sets **device-bound** (security keys,
   Microsoft Authenticator) vs **synced** passkeys. For claims agents handling customer data, prefer device-bound.
5. Select **Save**.

![Authentication method policies: Passkey and TAP on, SMS and Voice call off](img/t1-01-step-02-methods-list.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

![Passkey (FIDO2) targets: All users and T1-01 Claims pilot](img/t1-01-step-02-passkey-targets.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

*In this tenant passkeys and TAP were already on for **All users** before the lab ran (the default). The lab adds
the pilot group on top, and `teardown.ps1` puts the targets back exactly as they were.*

## Step 3 · Temporary Access Pass
*Code: `deploy.ps1` Step 3, and `-IssueTap` to issue the passes.*

1. Go to **Authentication methods > Policies > Temporary Access Pass**.
2. Set Enable to On and add the target **T1-01 Claims pilot**.
3. **Configure:**
   - Minimum lifetime 1 hour.
   - Maximum lifetime 8 hours.
   - Default lifetime 1 hour.
   - One-time use: **Yes**.
   - Length 8.
4. To issue a pass, go to **Entra ID > Users > t101.claims1 > Authentication methods > Add authentication method >
   Temporary Access Pass**. The user signs in at https://aka.ms/mysecurityinfo with the TAP and adds a passkey.

![TAP settings: 1 to 8 hours, one-time use, 8 characters](img/t1-01-step-03-tap-settings.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

## Step 4 · Remove SMS and voice for the pilot
*Code: `deploy.ps1` Step 4.*

1. Go to **Authentication methods > Policies > SMS > Exclude > Add group > T1-01 Claims pilot > Save**.
2. Do the same for **Voice call**.

*Why:* SMS and voice can be phished and SIM-swapped, and they are the methods an attacker's "help desk" call tries to
reset.

*In a new tenant SMS and Voice call are usually already off for everyone (the methods list above shows **No**). The
exclusion still matters: it keeps the pilot off them if someone switches them on later.*

## Step 5 · Custom banned passwords (portal only)
*No code: there's no documented Graph path (facts F19). `verify.ps1` shows MANUAL.*

1. Go to **Entra ID > Authentication methods > Password protection**.
2. Set **Enforce custom list** to Yes.
3. In **Custom banned password list**, add your company's own words, for example: `harbourline`, `mutual`, `claims`,
   `insurer`, and your city and product names. One per line, up to 1,000 terms of 4–16 characters each.
4. Select **Save**.

![Password protection page before Step 5: Enforce custom list is still No](img/t1-01-step-05-password-protection.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

## Step 6 · SSPR with strong methods only (portal only)
*No code (facts F20). `verify.ps1` shows MANUAL.*

1. Go to **Entra ID > Password reset > Properties**. Set Self service password reset enabled to **Selected**, then
   choose **T1-01 Claims pilot**.
2. Under **Authentication methods**, set the number of methods required to reset to **2**.
3. Don't rely on SMS or voice for the pilot. After the methods-policy migration, the methods allowed for reset follow
   the **Authentication methods policy** you set in Steps 2–4. Check **Authentication methods > Policies > Manage
   migration**: when it shows *Migration complete*, the legacy SSPR method list is ignored.
4. On a migrated tenant the **Password reset > Authentication methods** page only offers **Security questions**;
   leave it unticked. Microsoft retires security questions for reset in **March 2027**.

![Password reset methods page: only Security questions left, retiring March 2027](img/t1-01-step-06-sspr-methods.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

## Step 7 · Intune compliance policy
*Code: `deploy.ps1` Step 7.*

1. Go to **Intune admin center > Devices > Compliance > Create policy**, then **Platform: Windows 10 and later**.
2. Name it **T1-01 Windows compliance (claims)**.
3. Under **Device Health**, set to Require: BitLocker, Secure Boot, and Code integrity.
4. Under **Device Properties**, set Minimum OS version to `10.0.22631`.
5. Under **Actions for noncompliance**, choose Mark device noncompliant, **Immediately**.
6. Under **Assignments**, add **T1-01 Claims pilot**. Then select **Create**.

![Compliance policy properties: BitLocker, Secure Boot, Code Integrity required, min OS 10.0.22631](img/t1-01-step-07-compliance-settings.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

## Steps 8–13 · Conditional Access
*Code: `deploy.ps1` Steps 8–13 (Step 13 uses the beta endpoint).*

For every policy:
- Go to **Entra ID > Conditional Access > Policies > New policy**.
- Under **Users > Exclude**, add **only** the group *T1-01 Break-glass (CA exclusion)*.
- Set **Enable policy** to **Report-only**.

![Six T1-01 policies: five Report-only, Strict CAE Off](img/t1-01-step-08-ca-policy-list.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

### Step 8 · T1-01 Block legacy authentication
- **Users:** All users (exclude break-glass).
- **Target resources:** All resources.
- **Conditions > Client apps:** select Exchange ActiveSync clients and Other clients.
- **Grant:** Block access.

### Step 9 · T1-01 Require phishing-resistant MFA (claims + admins)
- **Users:** select **T1-01 Claims pilot**, plus these **Directory roles**:
  - Global Administrator
  - Privileged Role Administrator
  - Security Administrator
  - Conditional Access Administrator
  - Authentication Policy Administrator
  - Helpdesk Administrator
  - User Administrator
- **Target resources:** All resources.
- **Grant:** Grant access, then **Require authentication strength: Phishing-resistant MFA**.
- **Exam trap:** don't also tick *Require multifactor authentication*. The two can't be combined in one policy.

![Grant: Require authentication strength, Phishing-resistant MFA, policy in Report-only](img/t1-01-step-09-phish-resistant-mfa.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

### Step 10 · T1-01 Require compliant device (claims, Windows)
- **Users:** T1-01 Claims pilot.
- **Target resources:** All resources.
- **Conditions > Device platforms:** Windows.
- **Grant:** Require device to be marked as compliant.

### Step 11 · T1-01 Risky sign-in: phishing-resistant MFA
- **Users:** T1-01 Claims pilot.
- **Target resources:** All resources.
- **Conditions > Sign-in risk:** High and Medium.
- **Grant:** Require authentication strength: Phishing-resistant MFA.
- **Session:** Sign-in frequency set to **Every time**.
- **Note:** ID Protection's own risk policies retired on 1 October 2026, so risk lives in Conditional Access now.

### Step 12 · T1-01 High user risk: secure password change
- **Users:** T1-01 Claims pilot.
- **Target resources:** All resources.
- **Conditions > User risk:** High.
- **Grant:** Require multifactor authentication **and** Require password change. Choose *Require all the selected
  controls*.
- **Session:** Sign-in frequency set to Every time.
- **Note:** keep sign-in risk and user risk in separate policies.

### Step 13 · Block outside the office, with strict location enforcement

First the named location: **Entra ID > Conditional Access > Named locations > + IP ranges location**.
- **Name:** T1-01 Office (trusted egress IPs). Tick **Mark as trusted location**.
- **IP ranges:** every public egress IP your pilot users sign in from (`/32` for a single address). Check the
  **IP address** column in the sign-in logs if you're not sure. Miss one and that user is blocked once this is on.

![Named location T1-01 Office: IP ranges, trusted, used by T1-01 Strict CAE](img/t1-01-step-13-named-location.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

Then the policy, **T1-01 Strict CAE (claims)**:
- **Users:** T1-01 Claims pilot. Exclude T1-01 Break-glass.
- **Target resources:** Office 365.
- **Network / Locations:** include **Any network or location**, exclude **T1-01 Office (trusted egress IPs)**.
- **Grant:** **Block access**.
- **Session:** Customize continuous access evaluation, set to **Strictly enforce location policies**. (The older
  *Strict enforcement* option was rolled back by Microsoft; Graph now rejects it with error 1138.) Preview setting,
  so check the label on the day.
- **Enable policy:** **Off** for now. CAE controls can't be saved in **Report-only** (Graph returns error 1085), so
  this one stays off until you turn the other policies on. `deploy.ps1 -Enforce` switches it on with them.
- Microsoft's advice: test with a small group first, and only use strict location if your egress IPs are dedicated
  and known. Behind a shared or changing egress IP, don't turn it on.

![Strict CAE policy: any location except the office, Block access, Strictly enforce location policies, Off](img/t1-01-step-13-strict-location-policy.png)
*Captured 2026-12 after `deploy.ps1`. Portal labels move; if yours differ, look for the same setting names.*

**Watch the report-only results:** go to **Entra ID > Sign-in logs**, open a pilot user's sign-in, and check the
**Report-only** tab. Or use **Conditional Access > Insights and reporting**.

## Step 14 · Help-desk Face Check before any reset (portal only in this lab)
*No code here (facts F22). `verify.ps1` shows MANUAL. Face Check needs Entra Suite or the Face Check add-on; check the
pricing first.*

1. Go to **Entra ID > Verified ID > Overview > Add-ons > Face Check > Enable**.
2. Set the help-desk process: before issuing a TAP or a reset, the caller presents their **Verified Employee**
   credential with a **Face Check** match against its photo. No match means no reset, however convincing the voice
   sounds.

---

## Prove it
Run `scripts/verify.ps1`. Every automated check should say **PASS**, and Steps 5, 6 and 14 say **MANUAL**.

## Teardown
Run `scripts/teardown.ps1 -WhatIf`, then `scripts/teardown.ps1`.

To tear down by hand instead:
1. Delete the six T1-01 CA policies, then the T1-01 Office named location.
2. Delete the compliance policy.
3. Remove the pilot group from the FIDO2, TAP, SMS and Voice method targets.
4. Delete the two test users and the two T1-01 groups.
5. Clear the custom banned list if you added it only for the lab.
