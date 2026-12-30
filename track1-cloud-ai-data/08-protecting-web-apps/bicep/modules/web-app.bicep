// T1·08 · a tiny shop (or partner portal) on App Service. No code to upload: the server is one start-up line.
param name string
param location string
param planId string
param title string

@description('false = no public endpoint at all (the only way in is a private endpoint).')
param publicAccess bool

@description('true = the second lock: refuse anything that does not match allowRules.')
param restrict bool

@description('App Service access restriction rules used when restrict is true.')
param allowRules array = []

var server = 'require("http").createServer((q,s)=>{const p=q.url.split("?")[0];if(p==="/login"){s.writeHead(401);return s.end("wrong password")}if(p==="/prices"){s.writeHead(200,{"content-type":"application/json"});return s.end(JSON.stringify([{sku:"KET-01",price:24.99},{sku:"LMP-02",price:39.5}]))}s.writeHead(200,{"content-type":"text/html"});s.end("<h1>"+process.env.SITE_TITLE+"</h1>")}).listen(process.env.PORT||8080)'

resource app 'Microsoft.Web/sites@2024-04-01' = {
  name: name
  location: location
  kind: 'app,linux'
  properties: {
    serverFarmId: planId
    httpsOnly: true
    publicNetworkAccess: publicAccess ? 'Enabled' : 'Disabled'
    siteConfig: {
      linuxFxVersion: 'NODE|22-lts'
      // No single quotes here: App Service wraps the start-up command in them.
      appCommandLine: 'node -e "eval(process.env.SERVER_JS)"'
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      appSettings: [ { name: 'SITE_TITLE', value: title }, { name: 'SERVER_JS', value: server } ]
      // Step 5 · the second lock. Empty rules + Allow = the lock is off (the break-it).
      ipSecurityRestrictionsDefaultAction: restrict ? 'Deny' : 'Allow'
      ipSecurityRestrictions: restrict ? allowRules : []
      scmIpSecurityRestrictionsDefaultAction: 'Deny'
    }
  }
}

output id string = app.id
output hostName string = app.properties.defaultHostName
