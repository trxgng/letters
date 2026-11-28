-- Letters website: "Seen" ticks. The writer of a letter can see which of the people they picked have opened it.
-- Run once in Supabase > SQL Editor > New query > Run. Safe to run again.

create table if not exists public.seen (
  path text not null,
  person_id uuid not null references public.people(id) on delete cascade,
  seen_at timestamptz not null default now(),
  primary key (path, person_id)
);
alter table public.seen enable row level security;
revoke all on public.seen from anon, authenticated;

-- someone opened a letter (only counts for people it was sent to, not the writer)
create or replace function public.seen_mark(k text, l text) returns boolean
language plpgsql security definer set search_path = public as $$
declare me public.people;
begin
  me := public.who(k); if me.id is null then return false; end if;
  if not exists (select 1 from public.docs d where d.path = 'letters/' || l and d.owner_id <> me.id and me.id = any(d.readers)) then return false; end if;
  insert into public.seen (path, person_id) values ('letters/' || l, me.id) on conflict do nothing;
  return true;
end $$;

-- who has opened the letters I wrote
create or replace function public.seen_get(k text) returns table (letter text, person_id uuid, seen_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
declare me public.people;
begin
  me := public.who(k); if me.id is null then return; end if;
  return query select substr(s.path, 9), s.person_id, s.seen_at
    from public.seen s join public.docs d on d.path = s.path
    where d.owner_id = me.id and s.person_id = any(d.readers);
end $$;

grant execute on function public.seen_mark(text, text), public.seen_get(text) to anon, authenticated;

select 'All set. Seen ticks are on.' as result;
