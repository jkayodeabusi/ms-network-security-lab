# Securing GitHub Enterprise with Microsoft Entra ID: Controlling Who Gets In, What They Can Access, and When They Lose Access

## 1. The problem I wanted to solve

Imagine a bank with 600 software developers.

The developers are moving from an old, self-hosted code management system to GitHub. They now have a central place to write code, collaborate, manage projects and build applications.

But the bank has a problem.

Every developer needs an account to access company resources. Some developers join, others change teams, and some eventually leave the company.

The company needs to make sure that when someone joins, they get the right access; when they change roles, their access changes; and when they leave, their access is removed.

Now imagine a developer called Tomas.

Tomas leaves the bank in March. The HR and identity systems correctly show that he is no longer an employee. But in August, someone discovers that his personal GitHub account is still a member of one of the company's organizations.

He still has access to company resources, and he has even forked an internal repository.

The problem is no longer just about managing GitHub accounts. It is about making sure that the company's identity system and its developer platform agree on who should have access.

That is the business problem I wanted to address with this project.

## 2. What I wanted to achieve

My objective was to explore how a company can connect Microsoft Entra ID with GitHub Enterprise so that identity, sign-in, user provisioning and developer access are centrally controlled.

In simple terms, I wanted to answer five questions:

- How does GitHub know that someone is a legitimate company employee?
- How does a developer sign in securely?
- How does GitHub know which employees should have accounts?
- What happens automatically when an employee joins, changes roles or leaves?
- How can the organization monitor activities and maintain control over its code?

The idea is to make Microsoft Entra ID the authority for employee identities and use GitHub Enterprise to provide a controlled environment for software development.

## 3. How the people, processes and technology work together

Think about this as a relationship between three things.

### The people

There are several people involved:

**The employee or developer:** Needs access to GitHub to work on company projects.

**The IT or identity administrator:** Manages employee identities, groups and access through Microsoft Entra ID.

**The GitHub enterprise administrator:** Establishes company-wide security policies and controls how developers use GitHub.

**The security team:** Monitors activity, investigates suspicious behaviour and checks that security controls are working.

**Management:** Defines the organization's expectations around access, security and acceptable use.

### The process

The company establishes a consistent process for managing a developer's access throughout their employment.

- An employee joins the company.
- Their identity is created and managed in Microsoft Entra ID.
- They are assigned to the appropriate group.
- Their GitHub account is provisioned.
- They sign in through the company's identity system.
- Their team membership determines what company resources they can access.
- If they change roles, their group membership and access are updated.
- When they leave, their GitHub account is suspended through the provisioning process.

The important point is that IT should not have to rely on someone manually remembering to remove access from every GitHub organization.

### The technology

I used the following technologies and concepts to explore this:

- **Microsoft Entra ID:** The company's central identity platform. It manages employees, groups and authentication.
- **GitHub Enterprise Cloud:** The company's managed environment for software development.
- **Enterprise Managed Users (EMU):** Allows the company to own and control developer accounts rather than relying on employees' personal GitHub identities.
- **OIDC Single Sign-On (SSO):** Connects GitHub sign-in to Microsoft Entra ID.
- **SCIM provisioning:** Automatically creates, updates and suspends user accounts based on identity information.
- **Conditional Access:** Applies access conditions, including IP-based restrictions in this project.
- **GitHub Teams:** Organizes developers into teams based on their Entra group membership.
- **Azure Event Hubs:** Receives GitHub audit and Git events for centralized monitoring.
- **PowerShell and Bicep:** Help automate checks, apply configurations and deploy supporting Azure infrastructure.

Each technology has a different responsibility, but they work together to protect the company's developer environment.

## 4. How the solution works in real life

Let's follow Tomas through his employment at the bank.

### Stage 1: Before Tomas joins

The bank first decides how it wants to manage its developers.

Rather than allowing employees to use personal GitHub accounts for company work, it chooses Enterprise Managed Users.

This means the company owns and manages the identities used within its GitHub enterprise.

This is an important architectural decision because the enterprise account model cannot simply be converted later.

### Stage 2: Tomas joins the bank

The IT team creates Tomas's employee identity in Microsoft Entra ID.

He is assigned to the appropriate developer group.

SCIM provisioning allows Microsoft Entra ID to communicate with GitHub and create his managed account.

Instead of an administrator manually creating and maintaining his account, the identity systems handle the provisioning process.

### Stage 3: Tomas signs in

When Tomas wants to access GitHub, he uses the company's single sign-on process.

Microsoft Entra ID authenticates him through OIDC.

Conditional Access applies the configured IP-based conditions, including checks associated with token use.

This creates a more controlled sign-in experience and reduces dependence on separate, unmanaged identities.

### Stage 4: Tomas gets access to his team's work

Tomas belongs to a developer group in Entra ID.

That group is connected to a corresponding GitHub team.

The team receives access to the repositories needed for its work.

This is important because the organization can manage access through groups and teams rather than assigning permissions to individuals one by one.

The project also establishes restrictive member policies.

For example, the baseline sets ordinary member permissions to none and restricts repository creation and forking.

The objective is to avoid giving developers more freedom than the organization intends.

### Stage 5: The company introduces AI development tools

As the bank adopts GitHub Copilot, another security question appears.

Should every developer automatically have access to every new AI model, agent or integration?

The answer is no.

The project explores managing Copilot policies at the enterprise level so that decisions about models, agents and MCP servers are made centrally rather than left to individual organizations.

This is important because AI introduces another way company information and code can be accessed or processed.

### Stage 6: The security team monitors activity

The company also needs to know what is happening inside GitHub.

For example:

- Who changed repository settings?
- Who accessed or modified company resources?
- Who made important administrative changes?
- What Git activity should be investigated?

The project uses Azure Event Hubs as a destination for GitHub audit and Git events.

The intention is to create a record outside GitHub that the organization can use for monitoring and future security investigations.

The event hub connection uses a send-only key, so the integration is restricted to sending events rather than reading the event hub's settings.

### Stage 7: Tomas leaves the company

This brings us back to the original problem.

Tomas leaves the bank.

The identity team disables his account in Microsoft Entra ID.

SCIM provisioning is designed to communicate that change to GitHub, resulting in his managed account being suspended.

The company should not have to depend on a team lead remembering that Tomas once had access to a repository.

His access is tied to his managed identity and the provisioning process.

### Stage 8: What if Microsoft Entra ID goes down?

There is another important business consideration.

What happens if the company's identity platform becomes unavailable and administrators cannot use the normal sign-in process?

The project includes a break-glass recovery approach using a setup user and offline recovery codes.

These provide an emergency way to regain access when the normal identity provider is unavailable.

Emergency access must be protected, stored securely and tested.

## 5. What I actually built and demonstrated

I did not want this project to be just a diagram showing how the technologies should work.

I included scripts, configuration files, infrastructure-as-code, testing and evidence.

The implementation is organized into nine steps.

### Step 1 – Audit the existing GitHub organization

I created a PowerShell audit to inspect members, owners, privileges and credentials.

The objective is to understand the current security position before making changes.

### Step 2 – Choose the enterprise identity model

I documented why Enterprise Managed Users was selected over relying on personal GitHub accounts.

I also documented the architectural trade-offs of that decision.

### Step 3 – Connect Entra ID and GitHub

I documented the OIDC and SCIM configuration and included a PowerShell script to read back the Entra provisioning status.

### Step 4 – Establish security baselines

I created a PowerShell script to apply restrictive member privileges.

The script supports a preview mode, saves the original settings and reads back the changes.

### Step 5 – Connect teams to identity groups

I documented how GitHub teams can follow Entra groups so that repository access is managed through team membership.

### Step 6 – Send audit events to Azure

I used Bicep to define and deploy an Azure Event Hubs namespace and supporting resources.

I also created a script to demonstrate the permissions of the send-only key.

### Step 7 – Establish Copilot policies

I documented how enterprise administrators can centrally control AI features, models, agents and MCP servers.

### Step 8 – Prepare emergency access

I documented the setup user and recovery-code process to protect against an identity provider outage.

### Step 9 – Test what happens when someone leaves

I created a leaver audit that compares an employee roster against GitHub membership.

The objective is to identify people who have left the company but still appear in GitHub.

I also included offline test cases to compare the expected outcomes of different identity configurations, particularly the difference between using SAML without automated provisioning and using managed accounts with SCIM.

## 6. What I learned

The biggest lesson was that connecting two platforms does not automatically make them secure.

An organization can have Microsoft Entra ID managing employees correctly and still have a problem if GitHub maintains separate accounts that are not properly synchronized.

I learned the importance of connecting authentication, provisioning, group membership, repository permissions and monitoring.

I also learned that security needs to be considered beyond the initial sign-in.

It must cover the employee's entire lifecycle, from joining the organization to leaving it.

Another important lesson was that security controls need to be tested, their limitations understood and their results documented.

A configuration that looks correct on paper is not the same as one that has been successfully implemented and verified.

## 7. Why this matters to a business

This approach helps an organization:

- Maintain control over developer identities.
- Reduce the risk of former employees retaining access.
- Apply consistent access rules across development teams.
- Reduce manual account administration.
- Protect company code and intellectual property.
- Monitor administrative and development activity.
- Establish centralized controls over AI development tools.
- Maintain an emergency access process.

Ultimately, the organization wants developers to work efficiently without losing control of its identities, code and security.

## 8. My takeaway

This project helped me understand that DevSecOps is not only about securing code or adding security checks to a development pipeline.

It is also about securing the people, identities, platforms and processes that developers depend on to build and deliver software.

My focus was to explore how an organization can establish a trusted relationship between its identity platform and developer environment, automate user lifecycle management, apply consistent security policies and maintain visibility into activity.

The objective is simple: the right people should be able to access the right development resources, through the right identity, under the right security controls, and lose that access when they are no longer entitled to it.
