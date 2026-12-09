# Setup and deployment

PRM Business is its own product: separate GitHub repo, Supabase project and Vercel
project. Nothing here touches the PRM Studio website.

## 1. GitHub

```bash
cd prm-business
pnpm install            # generates pnpm-lock.yaml
pnpm format             # one-time Prettier pass
pnpm lint && pnpm typecheck && pnpm test
git init -b main
git add . && git commit -m "feat: phase 0 and 1 foundation"
```

1. On GitHub create a **private**, empty repository named `prm-business` (no README/.gitignore).
2. `git remote add origin git@github.com:<owner>/prm-business.git && git push -u origin main`
3. Settings > Branches: protect `main`, require pull requests and the CI checks
   `Lint, types and unit tests` and `Database migrations and pgTAP tests`.

## 2. Supabase

**Local (development and tests)**

1. Install Docker Desktop and the Supabase CLI.
2. `pnpm db:start` (prints `API URL` and `anon key`), put them in `.env.local`.
3. `pnpm db:test` must report all files passing.

**Hosted project**

1. supabase.com > New project (name `prm-business`, strong DB password stored in your password manager, region closest to your customers).
2. Authentication > Sign In / Providers: **disable "Allow new users to sign up"** (invite-only pilot). Keep email confirmation on.
3. Authentication > URL Configuration: Site URL = your production URL; add the Vercel preview pattern and `http://localhost:3000/**` as redirect URLs.
4. Link and push the migrations:
   ```bash
   supabase login
   supabase link --project-ref <project-ref>
   supabase db push
   ```
5. Project Settings > API: copy the **Project URL** and the **anon/publishable key**.
   Do not copy the service-role key anywhere yet (it is first needed in Phase 2, server-only).

**Provision a pilot customer** (until the invitation UI exists):

1. Authentication > Users > **Invite user** (works with public sign-ups disabled).
2. Once the profile exists, run in the SQL editor:
   ```sql
   select public.admin_create_company('Ferretería Ejemplo', 'hardware_store', '<user-uuid>');
   ```

## 3. Vercel

1. vercel.com > Add New > Project > import the `prm-business` repo. Framework: Next.js (auto-detected). Leave build/output defaults.
2. Settings > General > Node.js Version: **22.x**.
3. Settings > Environment Variables (Production and Preview):
   - `NEXT_PUBLIC_APP_URL`: the deployment URL, no trailing slash
   - `NEXT_PUBLIC_SUPABASE_URL`: from Supabase
   - `NEXT_PUBLIC_SUPABASE_ANON_KEY`: from Supabase
   Prefer a **separate Supabase project for Preview** deployments so test data never mixes with real customers.
4. Deploy. Check `https://<deployment>/api/health` returns `{"status":"ok"}`.
5. Domain (once confirmed, e.g. `business.prmstudio.com`): Settings > Domains > Add, then create the DNS
   record Vercel displays (usually a `CNAME` for `business` pointing to Vercel) in the prmstudio.com DNS zone.
   This only adds a DNS record; the marketing site's code and deployment are untouched.
   Update `NEXT_PUBLIC_APP_URL` and the Supabase Site URL to the final domain.

## Notes

- Until Phase 2, the deployed shell has no authentication and shows no business data. `robots` is set to `noindex`.
- Never commit `.env.local`. `.env.example` contains no values.
