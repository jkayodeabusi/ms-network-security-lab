# T1-24 click-through guide

**Screenshots are pending** (nothing has been run live). Portal labels below are from Microsoft Learn on 2026-12-30 and have not been checked on screen.

## Step 1 - Turn on Defender CSPM (paid after the trial)
*Code: `scripts/deploy.ps1`, Step 1*
1. Azure portal > **Microsoft Defender for Cloud** > **Environment settings** > your subscription.
2. **Defender CSPM** > **On**. Open **Settings** and keep **Agentless scanning for machines** on. Only a subscription Owner gets the scanner turned on.
3. **Save**.

## Step 2 - Deploy both ends
*Code: `bicep/`, `aws/web-vm.yaml`, `scripts/deploy.ps1`, Steps 2 to 4*
Run `deploy.ps1`. Check in the portal: the storage account `stt124...` with a `subscribers` container; in AWS, **EC2** > the instance `t124-web`.

## Step 3 - Connect both AWS accounts
*Portal only in this lab: Defender for Cloud generates the CloudFormation template you run in AWS. Read back by `verify.ps1`, Step 3.*
Do this once per account.
1. **Defender for Cloud** > **Environment settings** > **Add environment** > **Amazon Web Services**.
2. Name it, choose **Single account**, pick your AWS region, this subscription and `rg-t124-copperwick`.
3. Enter the AWS account ID. **Next: Select plans**.
4. Turn **Servers**, **Databases** and **Containers** off. Keep **Defender CSPM** on, open its **Settings**, and leave only **Agentless scanning** on. Turn off sensitive data discovery, permissions management, CloudTrail ingestion, Kubernetes API access, registry access and both serverless options, then **Save**. Left on, the template also creates a CloudTrail trail, an S3 bucket and extra roles.
5. **Next: Configure access**. Choose **Least privilege access** and **AWS CloudFormation**.
6. Download the template and create the stack in that AWS account. Name it `t124-defender-connector`, so `teardown.ps1` can remove it.
   - If the account was onboarded to Defender before, the roles and the identity provider already exist and the stack rolls back. Don't edit the old roles: another tenant may be using them. Use **To customize the role names** to add a suffix such as `-t124`, and delete the `ASCDefendersOIDCIdentityProvider` resource from the template.
7. **Next: Review and generate** > **Create**.

## Step 4 - The secret finding
*Read back: `verify.ps1`, Step 5 (the path that uses it)*
After the first scan: **Recommendations** > "EC2 instances should have secrets findings resolved".

## Step 5 - The attack path
Azure portal: **Defender for Cloud** > **Attack path analysis**. Defender portal: **Exposure Management** > **Attack surface** > **Attack paths**. Open the path to the storage account and select each node.

Also try **Cloud Security Explorer** > template **VM with plaintext secret that can authenticate to a storage account**.

## Step 6 - The AI endpoint
*Code: `bicep/modules/ai.bicep`*
**Defender for Cloud** > **Recommendations**, filter on the lab's AI Services account `ai-t124-...`.

## Step 7 - Break the path
*Code: `deploy.ps1 -Fix`*
1. Storage account > **Configuration** > **Allow storage account key access** > **Disabled**.
2. AI Services account > turn key access off (`disableLocalAuth`, set by the code).
3. AWS **EC2** > **Security Groups** > the `t124` group > remove the inbound rule for port 80.

In real work you would also delete the file, rotate the key and give the server no stored secret at all.

## Optional - GCP (not run)
**Environment settings** > **Add environment** > **Google Cloud Platform**, choose a single project, keep Defender CSPM, then run the `gcloud` script it generates in Cloud Shell.
