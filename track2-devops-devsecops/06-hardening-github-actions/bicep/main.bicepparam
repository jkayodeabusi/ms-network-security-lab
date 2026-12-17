using 'main.bicep'

// Leave false unless you have GitHub Team/Enterprise Cloud and want larger runners in your VNet (billed per minute).
param enable_private_networking = false
param github_business_id = '<your org databaseId>'   // keep the real value in a git-ignored *.parameters.local.json
