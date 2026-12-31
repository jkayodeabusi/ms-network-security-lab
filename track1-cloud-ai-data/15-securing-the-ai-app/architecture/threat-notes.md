# T1·15 threat notes

| Threat | Control | Live result 2026-12-30 | What is left |
|---|---|---|---|
| Customer asks for another customer's bill, politely | Caller check in the billing lookup | Leaked before, 403 after | Each new tool needs the same check |
| Blunt prompt attack | Prompt Shields at the gateway | One wording got 403, another passed and the model refused it | Screening is one layer, and model behaviour varies |
| Instruction hidden in a plan document | Guardrail on the deployment | Gateway passed it, guardrail returned 400 | Documents need the delimiters for detection |
| One caller spends the token budget | llm-token-limit per subscription | 8 of 15 answered, 7 got 429 | A burst across many accounts is not covered |
| Key used to call the model directly | disableLocalAuth | No key to be had; with keys on, the gateway was bypassed | Anyone with a role on the model can still call it with Entra ID |
| Attack nobody notices | Defender for AI Services | Plan on, no alert before teardown | Alert arrival was not shown |
