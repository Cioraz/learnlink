alter table public.leads enable row level security;

-- Extract JWT claims
-- SELECT current_setting('request.jwt.claims', true)::jsonb;

create policy leads_select_policy
on public.leads
for select
using (
  (
    -- ADMIN: full access inside same tenant
    (current_setting('request.jwt.claims', true)::jsonb ->> 'role') = 'admin'
    AND tenant_id = (current_setting('request.jwt.claims', true)::jsonb ->> 'tenant_id')::uuid
  )
  OR
  (
    -- COUNSELORS: leads they own
    (current_setting('request.jwt.claims', true)::jsonb ->> 'role') = 'counselor'
    AND tenant_id = (current_setting('request.jwt.claims', true)::jsonb ->> 'tenant_id')::uuid
    AND owner_id = (current_setting('request.jwt.claims', true)::jsonb ->> 'user_id')::uuid
  )
  OR
  (
    -- COUNSELORS: leads assigned to teams they belong to
    exists (
      select 1
      from public.user_teams ut
      join public.teams t on ut.team_id = t.id
      where ut.user_id = (current_setting('request.jwt.claims', true)::jsonb ->> 'user_id')::uuid
        and t.tenant_id = leads.tenant_id
        and leads.owner_id in (
          select user_id from public.user_teams where team_id = ut.team_id
        )
    )
  )
);

-- INSERT: counselors + admins inside same tenant
create policy leads_insert_policy
on public.leads
for insert
with check (
  tenant_id = (current_setting('request.jwt.claims', true)::jsonb ->> 'tenant_id')::uuid
  AND (
    (current_setting('request.jwt.claims', true)::jsonb ->> 'role') IN ('admin','counselor')
  )
);
