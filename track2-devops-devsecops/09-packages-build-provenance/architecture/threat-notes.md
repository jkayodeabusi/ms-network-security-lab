# T2·09: threat notes

| Threat | Example at Orrin | Control in this lab | Left for later |
|---|---|---|---|
| **Spoofing:** a package with an invented name | an assistant suggests it, an attacker registered it | Reader role and the view | firewall for laptops and agents |
| **Spoofing:** a public package with your internal name | a "newer" `@orrin/dose-units` on npmjs | external versions are off by default (facts F7) | reserve your scope on npmjs |
| **Tampering:** a new version of a good package turns bad | a hijacked maintainer | 14-day wait, one exact version, lockfile fingerprints | T2·13 finds bad versions you already have |
| **Tampering:** the file changes after the build | someone replaces the download | immutable release; one byte fails the check | — |
| **Elevation:** a package runs code in the build | a `postinstall` script | `--ignore-scripts`; the build job can't sign | runner egress (T2·06) |
| **Repudiation:** "I built it by hand, it's the same" | `side-door.yml` | `--signer-workflow` | — |
| **Bypass:** the build stops using the feed | one line in `.npmrc` | CODEOWNERS on the file | network that only reaches the feed |
| **Information disclosure:** the public log | org and repo name in Sigstore | a test org; private repos need Enterprise Cloud | — |

## AI-specific
- [AI attack] Slopsquatting: assistants invent package names, and attackers register them. The control doesn't need to know that the name was
  invented. It only needs to know that nobody approved it.
