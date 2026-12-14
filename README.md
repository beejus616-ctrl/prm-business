# PRM Business

Multi-tenant inventory and operations platform for small and medium businesses.
First vertical: hardware stores (_ferreterías_). Built to support coffee shops,
restaurants and retail next, on one shared inventory engine.

> **Status: invite-only demo.** Sign-in, the inventory dashboard, product catalog,
> and inventory entry/exit/return flows are implemented. Supplier management,
> reports, customer records, and self-service business onboarding are still in progress.
> The demo uses a hosted Supabase database and should contain test data only.
> PRM Business is an independent product: it shares no code, repository,
> deployment or configuration with the PRM Studio marketing website.

## Stack

Next.js (App Router) · TypeScript (strict) · Tailwind CSS 3 · Supabase (Postgres,
Auth, Row Level Security) · pnpm · Vitest · pgTAP · Vercel · GitHub Actions.
UI language: Spanish (es-MX). Currency: MXN.

## Requirements

- Node.js 22 (see `.nvmrc`) and pnpm 9 (`corepack enable`)
- Docker Desktop and the [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started) for the local database and database tests

## Quick start

```bash
pnpm install                 # also creates pnpm-lock.yaml: commit it
cp .env.example .env.local   # then fill the Supabase values (see below)
pnpm dev                     # http://localhost:3000
```

The application shell runs without Supabase credentials. Anything that talks to
the database needs them.

### Local database

```bash
pnpm db:start   # starts local Supabase and applies supabase/migrations
                # prints the local API URL and anon key for .env.local
pnpm db:test    # runs the pgTAP suites in supabase/tests/database
pnpm db:reset   # rebuilds the local DB from migrations
pnpm db:types   # regenerates src/types/database.ts from the schema
```

## Scripts

| Script                           | Purpose                                      |
| -------------------------------- | -------------------------------------------- |
| `pnpm dev` / `build` / `start`   | Next.js development, production build, serve |
| `pnpm lint`                      | ESLint (flat config, `next/core-web-vitals`) |
| `pnpm typecheck`                 | `tsc --noEmit` in strict mode                |
| `pnpm test`                      | Vitest unit tests                            |
| `pnpm format` / `format:check`   | Prettier (+ Tailwind class sorting)          |
| `pnpm db:*`                      | Supabase CLI helpers (see above)             |

## Project layout

```
src/app/(app)/        Application shell and module routes (Spanish URLs)
src/components/       shell/ (navigation) and ui/ (shared primitives)
src/lib/              env validation, es-MX copy, formatting, Supabase clients
supabase/migrations/  Version-controlled schema, RLS and functions
supabase/tests/       pgTAP database tests
tests/unit/           Vitest unit tests
docs/                 DATABASE.md (security model), DEPLOYMENT.md (setup)
```

## Security principles

- Authorization is enforced in PostgreSQL (RLS, column privileges, constraints), never in the UI.
- Browser code uses only the public key. The service-role key is server-only and not used yet.
- Stock changes only through `public.record_movement()`. The movement ledger is append-only.
- No real credentials in the repository. `.env.example` is a template only.

Details: [`docs/DATABASE.md`](docs/DATABASE.md). Setup and deployment:
[`docs/DEPLOYMENT.md`](docs/DEPLOYMENT.md).

## Roadmap

| Phase | Scope                                                       |
| ----- | ----------------------------------------------------------- |
| 0     | Foundation and application shell (done)                     |
| 1     | Database: tenancy, RLS, ledger, tests (done)                |
| 2     | Authentication, invitations and protected routes (pilot)    |
| 3     | Product catalog and archive flow (pilot)                    |
| 4     | Inventory movement entry, exit and return (pilot)           |
| 5     | Supplier management and customer records                    |
| 6     | Inventory dashboard (basic); reports remain in progress     |
| 7     | Production hardening, monitoring and backups                |
| 8     | Business onboarding and additional business types           |

© PRM. All rights reserved. PRM owns this software, its source code and architecture.
