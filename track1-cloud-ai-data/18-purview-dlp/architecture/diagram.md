# T1·18 · Preventing Data Leaks with Microsoft Purview DLP: architecture

**Interactive version:** `architecture/solution-report.html` in this folder. Pick a path or a phase, or play the story.

> Status: partly run live on 2026-12-30, in simulation. Nothing was blocked. ⏳ marks what hasn't been built or tested live.

```mermaid
flowchart LR
  person["Researcher<br/>has to share"]
  subgraph TENANT["Brackenfold tenant · Microsoft Purview and Exchange"]
    sit["① Formulation code<br/>sensitive information type"]
    files["② Mail, files and chat<br/>DLP policy"]
    order["③ Rule order<br/>one code: say why<br/>recipe book: no"]
    laptop["Work laptop ⏳<br/>not onboarded yet"]
    jit["④ Just-in-time protection ⏳"]
    dev["④ Devices<br/>DLP policy"]
    apps["⑤ Defender for Cloud Apps ⏳<br/>old file policies"]
    rule["⑥ Mail flow rule ⏳"]
    ome["⑥ Partner mail template ⏳<br/>closes after 7 days"]
    cop["⑦ Copilot prompts<br/>DLP policy"]
    chat["Copilot"]
    check["verify.ps1<br/>reads the mode"]
  end
  out["Someone outside"]
  ai["Public AI website"]
  partner["Research partner"]

  sit -- "one definition" --> files
  sit --> dev
  sit --> cop
  person -- "mail, link, chat" --> files --> order
  order -. "✗ or say why" .-> out
  person --> laptop
  laptop -- "paste, upload" --> dev
  laptop -- "file not checked yet" --> jit --> dev
  dev -. "✗ paste and upload" .-> ai
  person -- "prompt" --> cop -. "✗ no answer" .-> chat
  person -- "[Partner] in the subject" --> rule --> ome -- "encrypted" --> partner
  apps -- "move the rules" --> files
  check -- "is it really on?" --> dev
```

## Trust boundaries
1. **Person → Purview.** We trust the person and expect mistakes. The policy tip explains, and an override asks for a reason.
2. **Tenant → outside.** Mail, links and chat with people outside the company. This is where the first two rules decide.
3. **Laptop → browser.** The text leaves from the clipboard, so no mail or file rule ever sees it. Only a device rule can.
4. **Person → Copilot.** Our own AI, inside the tenant. The rule reads the text of the prompt.
5. **Tenant → partner.** The one way out we want people to use: encrypted, and closed after seven days.

## Data plane vs control plane
- **Data plane:** mail, files, chat, the clipboard and prompts. The lab uses made-up codes only (`samples/`).
- **Control plane:** the information type, three DLP policies with four rules, one mail template and one mail flow rule. All start with
  `T1-18`, so teardown can find them.

## What this design doesn't see
- A photo of the screen, or somebody typing the formulation on their own phone.
- Pasting in Chrome or Firefox on Windows without the Purview extension.
- A formulation written without its code.
