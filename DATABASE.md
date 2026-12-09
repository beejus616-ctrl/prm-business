# Database and security model

All schema lives in `supabase/migrations` (applied in filename order).

| Migration                        | Contents                                                              |
| -------------------------------- | --------------------------------------------------------------------- |
| `…000100_foundation.sql`         | enums, `companies`, `profiles`, `company_members`, helpers, RLS, `admin_create_company` |
| `…000200_catalog.sql`            | `categories`, `suppliers`, `products`, `product_suppliers`, RLS, stock guard |
| `…000300_inventory_movements.sql`| append-only `inventory_movements`, `record_movement()`                |

## Tenancy

Every business table carries `company_id NOT NULL`. Child tables reference parents
through **composite foreign keys** `(id, company_id)`, so a row can never point at
another company's row, even if RLS were bypassed. Row Level Security is enabled on
all eight tables; there is no policy for `anon`.

## Roles

| Capability                         | Owner | Administrator | Employee |
| ---------------------------------- | :---: | :-----------: | :------: |
| Read company data                  |  yes  |      yes      |   yes    |
| Create/edit/delete catalog data    |  yes  |      yes      |    no    |
| Record entry / exit / return       |  yes  |      yes      |   yes    |
| Record **adjustment**              |  yes  |      yes      |    no    |
| Rename company / change settings   |  yes  |      no       |    no    |
| Change or remove members           |  any  |  non-owners   |    no    |
| Grant the owner role               |  yes  |      no       |    no    |

A company always keeps at least one owner (trigger). Adding members is not
possible from the client yet; it happens through `admin_create_company()` now and
the invitation flow in Phase 2.

> Decision to confirm: adjustments are restricted to owner/administrator because
> they change stock without a physical transaction. Say so if employees should
> also be allowed.

## Stock integrity

1. `products.current_stock` has **no INSERT/UPDATE privilege** for client roles.
2. A trigger rejects any change not made inside `record_movement()` (transaction-local flag).
3. `record_movement()` locks the product row (`FOR UPDATE`), validates, inserts the
   movement and updates stock in one transaction. Concurrent movements serialise.
4. `CHECK (current_stock >= 0)` is the final safeguard; negative stock is always blocked.
5. `inventory_movements` rejects UPDATE, DELETE and TRUNCATE for every role (triggers),
   and clients have no write privileges on it. Corrections are new movements.
6. Products, suppliers and companies referenced by movements cannot be deleted
   (`ON DELETE RESTRICT`); deactivate products and suppliers instead.

## SECURITY DEFINER review

| Function                              | Schema  | Why definer                              | Hardening                                                        |
| ------------------------------------- | ------- | ---------------------------------------- | ---------------------------------------------------------------- |
| `is_company_member`, `has_company_role`, `can_manage_company`, `shares_company_with` | private | read `company_members` without RLS recursion | `search_path = ''`, identity from `auth.uid()` only, not exposed by the API, no `anon` access |
| `handle_new_user`                     | private | create profile on signup                 | `search_path = ''`, reads only `full_name` (length-capped)       |
| `protect_last_owner`                  | private | see all owners regardless of caller RLS  | `search_path = ''`, locks the company row                        |
| `record_movement`                     | public  | write stock/ledger past column revokes   | `search_path = ''`, membership + role checked from `auth.uid()`, `created_by` never client-supplied, no `anon` |
| `admin_create_company`                | public  | provision tenant + owner                 | `search_path = ''`, EXECUTE only for `service_role`              |

## Known limits (tracked for later phases)

- Employees can read `purchase_price`. If cost must be hidden from them, expose a view without it (Phase 3).
- Superusers/table owners can disable triggers; that is an infrastructure action, outside the app.
- Parallel-movement stress tests need a multi-session harness (Phase 4). The row lock and constraints are in place now.
- `src/types/database.ts` is generated (`pnpm db:types`) once the CLI and Docker are available.

## Tests

`supabase/tests/database/*.test.sql` (pgTAP, run with `pnpm db:test`, each file rolls back):

1. `01_security_posture`: RLS on every table, grants, SECURITY DEFINER hygiene
2. `02_tenant_isolation`: cross-company reads/writes/RPC, composite FKs
3. `03_role_permissions`: owner/admin/employee, escalation attempts, last owner, provisioning
4. `04_inventory_movements`: ledger invariants, immutability, direct-write blocks, check constraints
5. `05_integrity_constraints`: value constraints, uniqueness, referential integrity
