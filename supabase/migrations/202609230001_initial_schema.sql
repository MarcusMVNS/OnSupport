begin;

create table public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 2 and 120),
  corporate_email text not null,
  code text not null unique default ('ORG-' || upper(replace(gen_random_uuid()::text, '-', ''))),
  created_at timestamptz not null default now()
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  company_id uuid not null references public.companies(id),
  full_name text not null check (length(trim(full_name)) between 2 and 120),
  role text not null default 'requester' check (role in ('admin', 'technician', 'requester')),
  status text not null default 'pending' check (status in ('pending', 'active', 'blocked', 'rejected')),
  created_at timestamptz not null default now(),
  unique (id, company_id)
);
create index profiles_company_idx on public.profiles(company_id);

create table public.tickets (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id),
  requester_id uuid not null,
  title text not null check (length(trim(title)) between 3 and 200),
  description text not null check (length(trim(description)) between 1 and 10000),
  status text not null default 'open' check (status in ('open', 'in_analysis', 'in_progress', 'resolved')),
  created_at timestamptz not null default now(),
  foreign key (requester_id, company_id) references public.profiles(id, company_id)
);
create index tickets_company_idx on public.tickets(company_id, created_at desc);
create index tickets_requester_idx on public.tickets(requester_id);

create table public.ticket_messages (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid not null references public.tickets(id) on delete cascade,
  author_id uuid not null references public.profiles(id),
  body text not null check (length(trim(body)) between 1 and 10000),
  created_at timestamptz not null default now()
);
create index ticket_messages_ticket_idx on public.ticket_messages(ticket_id, created_at);

-- Only the signup event can create a membership. Client metadata never grants
-- administrative privileges in an existing organization.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  organization_id uuid;
  member_role text := 'requester';
  member_status text := 'pending';
  metadata jsonb := new.raw_user_meta_data;
begin
  if metadata->>'registration_type' = 'company' then
    if coalesce(trim(metadata->>'corporate_email'), '') = '' then
      raise exception 'Corporate email is required';
    end if;
    insert into public.companies(name, corporate_email)
    values (trim(metadata->>'company_name'), trim(metadata->>'corporate_email'))
    returning id into organization_id;
    member_role := 'admin';
    member_status := 'active';
  elsif metadata->>'registration_type' = 'member' then
    select id into organization_id from public.companies
    where code = upper(trim(metadata->>'company_code'));
    if organization_id is null then
      raise exception 'Invalid company code';
    end if;
  else
    raise exception 'Registration type is required';
  end if;
  insert into public.profiles(id, company_id, full_name, role, status)
  values (new.id, organization_id, trim(metadata->>'full_name'), member_role, member_status);
  return new;
end;
$$;
revoke all on function public.handle_new_user() from public, anon, authenticated;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

-- These helpers bypass profile RLS to avoid recursive policies. They only
-- disclose permissions for the current authenticated user.
create function public.is_company_member(target uuid, allowed_roles text[])
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles
    where id = (select auth.uid()) and company_id = target
      and status = 'active' and role = any(allowed_roles));
$$;
revoke all on function public.is_company_member(uuid, text[]) from public, anon;
grant execute on function public.is_company_member(uuid, text[]) to authenticated;

alter table public.companies enable row level security;
alter table public.profiles enable row level security;
alter table public.tickets enable row level security;
alter table public.ticket_messages enable row level security;

revoke all on public.companies, public.profiles, public.tickets, public.ticket_messages from anon, authenticated;
grant select on public.companies, public.profiles, public.tickets, public.ticket_messages to authenticated;
grant insert (company_id, requester_id, title, description) on public.tickets to authenticated;
grant insert (ticket_id, author_id, body) on public.ticket_messages to authenticated;
grant update (status) on public.tickets to authenticated;

create policy company_read on public.companies for select to authenticated
using (exists (select 1 from public.profiles where id = (select auth.uid()) and company_id = companies.id));
create policy profile_read on public.profiles for select to authenticated
using (id = (select auth.uid()) or public.is_company_member(company_id, array['admin']));
create policy ticket_read on public.tickets for select to authenticated
using (public.is_company_member(company_id, array['admin', 'technician'])
  or (requester_id = (select auth.uid()) and public.is_company_member(company_id, array['requester'])));
create policy ticket_create on public.tickets for insert to authenticated
with check (requester_id = (select auth.uid())
  and public.is_company_member(company_id, array['admin', 'technician', 'requester']));
create policy ticket_update on public.tickets for update to authenticated
using (public.is_company_member(company_id, array['admin', 'technician']))
with check (public.is_company_member(company_id, array['admin', 'technician']));
create policy message_read on public.ticket_messages for select to authenticated
using (exists (select 1 from public.tickets where id = ticket_id));
create policy message_create on public.ticket_messages for insert to authenticated
with check (author_id = (select auth.uid()) and exists (select 1 from public.tickets where id = ticket_id));

-- Membership changes are atomic and serialized against changes to the caller.
-- Administrators cannot remove/demote administrators in this initial version.
create function public.review_member(member_id uuid, new_status text, new_role text default 'requester')
returns void language plpgsql security definer set search_path = '' as $$
declare
  caller public.profiles;
begin
  select * into caller from public.profiles where id = (select auth.uid()) for update;
  if caller.id is null or caller.status <> 'active' or caller.role <> 'admin' then
    raise exception 'Administrator access required' using errcode = '42501';
  end if;
  if new_status not in ('active', 'blocked', 'rejected') or new_status is null
    or new_role not in ('requester', 'technician') or new_role is null then
    raise exception 'Invalid membership values' using errcode = '22023';
  end if;
  update public.profiles set status = new_status, role = new_role
  where id = member_id and company_id = caller.company_id and role <> 'admin';
  if not found then
    raise exception 'Member unavailable' using errcode = '42501';
  end if;
end;
$$;
revoke all on function public.review_member(uuid, text, text) from public, anon;
grant execute on function public.review_member(uuid, text, text) to authenticated;

commit;
