# ADR-003: Rulesets change by pull request

**Status:** accepted · **Episode:** T2·04 · **Date:** 2026-12-24

## Context
Today nine owners can change a ruleset in a settings page. Nothing records why.

## Decision
- Ruleset files live in `platform/governance`. One approval from platform and one from security, through CODEOWNERS (T2·02).
- An automated job applies them with a small GitHub App (T2·03). A nightly job compares live rules with the files.
- **Two layers:** the enterprise ruleset is the floor; organizations add stricter rules. Rules add up, so a team can't go below the floor.
- Daily care uses a **custom organization role** (rulesets only) and the **security manager** role, not owner.
- AI agents may open a pull request here. They're never an approver.

## What we give up
A rule change takes minutes or hours, not one click. The app that applies rules is powerful, so `platform` has the fewest members
and its workflow is trusted by file and branch.

## Known gap
An owner can still change a rule by hand. This design makes that visible (nightly comparison, audit stream); it doesn't make it impossible.
