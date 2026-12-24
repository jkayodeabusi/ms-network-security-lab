# ADR-001: One main home, and one island

**Status:** accepted · **Episode:** T2·04 · **Date:** 2026-12-24

## Context
600 developers are moving to GitHub. Azure DevOps still holds work items and release pipelines. 18 people build the
card-switching system on a network with no internet connection.

## Decision
- **GitHub Enterprise Cloud with managed users** is the main home for code.
- **Azure DevOps** stays for boards and existing release pipelines. New pipelines start on GitHub Actions.
- **GitHub Enterprise Server** runs inside the isolated network for the 18, with self-hosted runners and no GitHub Connect.

## What we give up
- Cloud and Server each have their own enterprise account, and most policies are managed separately. The same baseline is set twice.
- Someone owns patching and backups of the server.

## Rejected
- **A, all in the cloud:** the isolated team can't reach it.
- **C, all self-hosted:** meets the isolation rule by giving 600 people a system the bank must run, for a rule that covers 18.
- **Data residency instead of a server:** answers *where* data is stored, not *whether* the network is connected.

## What would change our mind
- The isolation rule is lifted → retire the server.
- The last release pipeline has moved → Azure DevOps keeps Boards only, or goes.
- A regulator asks for code in a named region → data residency for the cloud part. It's a new enterprise, so decide early.
