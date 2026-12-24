# ADR-005: Production asks too

**Status:** accepted · **Episode:** T2·10 · **Date:** 2026-12-24

## Context
All the other lines are inside the pipeline. Someone with cluster or portal access can go around it.

## Decision
- **Kubernetes:** an admission policy that only starts images with a valid attestation from our trusted build. Try it in one namespace
  first, then the rest.
- **App Service and functions:** the deploy job checks the attestation, and only that job's identity has the role to deploy.
- **Everywhere:** no person has a standing role to deploy. Emergencies use the same pipeline (T2·08).

## What we give up
- Third-party images need their own rule, or your own signed copy.
- If the policy controller is down, new containers may not start. Decide before that day whether it fails open or closed, per tier.

## Rejected
- **Trust the pipeline's own check only:** it protects the people who use the pipeline.

## What would change our mind
- Most apps leave Kubernetes → the deploy job's check becomes the main one, and the role list matters more.
