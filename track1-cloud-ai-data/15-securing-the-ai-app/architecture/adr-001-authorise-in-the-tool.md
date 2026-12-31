# ADR 001: The billing lookup decides who may see a bill

Status: accepted, run live 2026-12-30.

## Context
Tideline Mobile's assistant can look up a bill. The model chooses the customer ID it passes to the lookup, and a customer can talk it into choosing someone else's. In the live run, a polite question about a flatmate's account returned that account's bill. It contained no attack words, so prompt screening had nothing to catch.

## Decision
The lookup compares the requested ID with the signed-in caller (the API Management subscription) and returns 403 when they differ. The model's choice of ID carries no authority.

Prompt Shields, the model guardrail, the token limit and Defender for AI Services stay as layers around it.

## Options not taken
- A system prompt telling the model to refuse. It is text the next message can argue with.
- Relying on prompt screening. It passed the question that leaked.

## Consequences
- Every tool the assistant gets needs its own check on the caller.
- A real app needs a customer identity provider in place of the subscription key used here.
