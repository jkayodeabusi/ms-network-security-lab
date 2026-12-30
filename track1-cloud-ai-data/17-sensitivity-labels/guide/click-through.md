# T1·17 · Click-through guide

Same end state as the scripts, step for step. When you're done, run `scripts/verify.ps1`.

> **Run in a dev or trial tenant.** Labels and policies are tenant-wide and can take up to 24 hours to show up.
> **Screenshots from a live run on 2026-12-30**, with private values pixelated. They show the objects the scripts made.
> Still to capture: the site label in SharePoint (Step 5) and the simulation results (Step 6).

**Before you start:** run `scripts/plant-company.ps1`. It makes the trial site, two groups for the rights, a clinical scientist
and a contractor. The contractor can open the trial site. That's the mistake this lab has to survive.

Everything below lives in the **Microsoft Purview portal** (purview.microsoft.com) unless a step says otherwise.

## Step 1 · A pattern: text shaped like a patient number

*Code: `deploy.ps1`, Step 1 · `rules/patient-number.xml`*

1. **Information Protection > Classifiers > Sensitive info types (classic) > Create sensitive info type**. Name: `T1-17 Patient number`.
2. Add a pattern. Primary element: the regular expression `\bBF-\d{6}-[ACDEH]\b`. Medium confidence.
3. Add a second pattern, high confidence, with the keywords `patient`, `participant` near it.

It finds anything with the right shape, training slides included.

![The patient number type with its two patterns](img/step1-patient-number.png)

## Step 2 · A list: only patients who are really ours

*Code: `deploy.ps1`, Step 2 · `upload-patient-list.ps1` · `rules/edm-schema.xml`, `rules/edm-rule.xml`*

1. In the Microsoft 365 admin center, make a security group called `EDM_DataUploaders` and add yourself.
2. **Information Protection > Classifiers > EDM classifiers (classic)**. Turn **New EDM experience** off, so you can name the schema.
3. **EDM schemas > Create EDM schema**. Name `T117Patients`. Fields: PatientID (searchable), FamilyName, DateOfBirth, SiteCode.
4. **EDM sensitive info types > Create**. Choose the schema. Primary element: PatientID, matched with `T1-17 Patient number`.
   Supporting elements: the other three. Name: `T1-17 Exact patient`.
5. Run `scripts/upload-patient-list.ps1`. It hashes the list on your computer and uploads only the hashes.

![The exact match classifier, waiting for its patient list](img/step2-edm.png)

The picture shows **Source file not uploaded yet**: we didn't run the upload tool on our test PC (see the README), so exact match finds nothing there.

## Step 3 · A form: the consent form

*Code: `deploy.ps1`, Step 3*

1. **Classifiers > Sensitive info types > Create Fingerprint based SIT**. Name: `T1-17 Consent form`.
2. Upload `sample-data/consent-form-blank.docx`. Low 40, medium 60, high 80. **Create**.

![The consent form fingerprint](img/step3-consent-form.png)

## Step 4 · The labels

*Code: `deploy.ps1`, Step 4 · the break-it line*

1. **Information Protection > Sensitivity labels > Create a label**. `T1-17 Internal`: files and emails, footer `Internal`.
2. `T1-17 Trial Restricted`: files and emails. Header and watermark `TRIAL RESTRICTED`. Under **Access control**, assign
   permissions now, access **never** expires, offline access **never**:
   - *T1-17 Clinical Team*: **Co-Author**.
   - *T1-17 Contractors*: **Custom**, with **View** and **View rights** only. Leave **Copy and extract content (EXTRACT)** off.
     This one tick decides whether Copilot can summarise the file for them.
3. `T1-17 Trial Site`: groups and sites. Private, no guests.

![The three labels](img/step4-labels.png)

![Clinical team Co-Author, contractors Custom](img/step4-access-control.png)

![Contractors have View content and View rights only](img/step4-contractor-rights.png)

## Step 5 · Publish, then label the site

*Code: `deploy.ps1`, Step 5 · `upload-files.ps1 -ContainerLabelId <id>`*

1. **Policies > Label publishing policies > Publish label**. All three labels, to you and the clinical scientist. Ask for a reason when
   somebody lowers a label.
2. Run `scripts/upload-files.ps1`. Files go up now, after the information types exist, so they get read with the new rules.
3. **SharePoint admin center > Active sites > T1-17 BRK-204 Trial > Settings > Sensitivity**: `T1-17 Trial Site`.

![The label policy and its three labels](img/step5-label-policy.png)

The SharePoint admin center can lag behind Entra: ours still showed **None** right after the group had the label.

A label on the site doesn't label the files inside it. That's the next step's job.

## Step 6 · Auto-labelling, in simulation

*Code: `deploy.ps1`, Step 6 · `deploy.ps1 -Enforce`*

**First:** audit log search must be on (**Purview > Audit**), or the policy can't be created. Turning it on can take up to an hour.

1. If **Information Protection** shows a banner about labels for files in SharePoint and OneDrive, turn it on. This is tenant-wide.
   Ours was already on: **Settings > Information Protection > Co-authoring** was ticked, which also turns file labels on.
2. **Policies > Auto-labeling policies > Create**. Custom. Location: the trial site only. Rule: `T1-17 Exact patient` **or**
   `T1-17 Consent form`. Label: `T1-17 Trial Restricted`. **Run policy in simulation mode**.
3. Come back in up to 12 hours. **Items to review** should show the results file and the completed consent form. It should not show
   the training slides or the canteen menu.
4. A person reads the list. Only then: **Turn on policy**.

![The auto-labelling policy in simulation](img/step6-policy.png)

## Step 7 · Portal only: the classifier and the explorers

1. Make the samples: `python sample-data/make_samples.py --seed state/seed`, then `upload-files.ps1 -Seed`. Wait an hour.
2. **Needs Microsoft 365 E5 or the E5 Compliance add-on.** **Classifiers > Trainable classifiers (classic) > Create trainable classifier**. Matching: `classifier-formulation` (60 files). Not
   matching: `classifier-other` (160 files). It can take a day or two.
3. **Explorers > Data explorer** and **Content explorer**. You need the List viewer or Content viewer role group. SharePoint
   counts can take up to 14 days.

![Our licences do not include trainable classifiers](img/step7-trainable.png)

Our test tenant has Office 365 E5 and EMS E5, which don't include it, so we didn't build the classifier.

## Step 8 · Old file shares: the scanner

*Code: `scripts/scanner/install-scanner.ps1`*

1. **Settings > Information Protection > Information protection scanner > Clusters > Add**: `T1-17`. The page stays empty until the
   Purview Information Protection client is deployed.
2. **Content scan jobs > Add**. Manual schedule, **Enforce off**. Add the share as a repository.
3. On the scanner computer, run the script. Read the report. Label files before you move them to the cloud.

![The scanner page before the client is deployed](img/step8-scanner.png)

We didn't run the scanner.

## Step 9 · Portal only: scans and other clouds

1. **Settings > Optical character recognition (OCR)**. **This costs money**: it needs Azure billing, and every page of a scanned PDF
   is one charge. It reads only images uploaded after you turn it on.
   We left it off.

   ![OCR settings, left off](img/step9-ocr.png)

2. **Defender portal > Settings > Cloud Apps > Information Protection > Microsoft Information Protection**: turn on automatic scanning
   for labels. File policies **retire on 2027-01-06 for SharePoint and OneDrive**, and on 2027-04-30 for other clouds. Use Step 6 for
   SharePoint and OneDrive.

![Defender for Cloud Apps label scanning, with the retirement dates](img/step9-cloudapps.png)

## Clean up

Capture first. Then `teardown.ps1 -Part Files`, and in a new window `teardown.ps1 -Part Purview`.
