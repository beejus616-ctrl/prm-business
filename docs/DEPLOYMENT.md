# Demo setup and deployment

PRM Business is its own product: separate GitHub repo, Supabase project and Vercel
project. Nothing here touches the PRM Studio website.

## 1. GitHub

```bash
cd prm-business
pnpm install
pnpm dev                 # http://localhost:3000
```

The repository already exists at `beejus616-ctrl/prm-business`. Never commit
`.env.local`; it contains local credentials and is excluded by `.gitignore`.

## 2. Supabase

**Local development**

1. Install Docker Desktop and the Supabase CLI only if you need a local database.
2. The current demo uses the hosted PRM Business Supabase project. Keep its URL
   and publishable key in `.env.local` for local development.

**Hosted project**

1. Use the existing `prm-business` project; its schema and invite-only Auth are configured.
2. In Authentication > URL Configuration, set Site URL to the deployed app URL.
   Allow that app's password-recovery/invitation redirect path and keep
   `http://localhost:3000/**` for local development.
3. Use only the **Project URL** and **publishable key** in the app environment.
   Never put a service-role key in browser code or commit it to Git.

**Add a pilot business member** (until the invitation UI exists):

1. Authentication > Users > **Invite user** (public sign-ups remain disabled).
2. Link the invited user to the intended business using the approved
   provisioning process; an Auth user alone does not grant access to business data.
   The owner account is already linked to `Ferretería Demo`.

## 3. Vercel

1. vercel.com > Add New > Project > import the `prm-business` repo. Framework: Next.js (auto-detected). Leave build/output defaults.
2. Settings > General > Node.js Version: **22.x**.
3. Settings > Environment Variables (Production):
   - `NEXT_PUBLIC_APP_URL`: the deployment URL, no trailing slash
   - `NEXT_PUBLIC_SUPABASE_URL`: from Supabase
   - `NEXT_PUBLIC_SUPABASE_ANON_KEY`: from Supabase
   Do not add service-role secrets. Use test data only in this demo deployment.
4. Deploy. Check `https://<deployment>/api/health` returns `{"status":"ok"}`.
5. Domain (once confirmed, e.g. `business.prmstudio.com`): Settings > Domains > Add, then create the DNS
   record Vercel displays (usually a `CNAME` for `business` pointing to Vercel) in the prmstudio.com DNS zone.
   This only adds a DNS record; the marketing site's code and deployment are untouched.
   Update `NEXT_PUBLIC_APP_URL` and the Supabase Site URL to the final domain.

## Notes

- The pilot includes sign-in, product catalog, inventory movements and a basic dashboard.
  Supplier management, customer records, reports and self-service business onboarding
  are not complete yet.
- The Vercel Hobby plan is for personal, non-commercial use. Do not use this demo for
  commercial operations until the hosting plan permits that use.
- `robots` is set to `noindex`; this hides the demo from search indexing, but does not
  replace sign-in or access controls.
- Never commit `.env.local`. `.env.example` contains placeholders only.
