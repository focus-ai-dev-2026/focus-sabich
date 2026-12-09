-- The menu table for the site. Run this file first, then seed.sql.
-- Safe to run again: every statement checks what already exists.

-- 1. The table. One row per dish.
create table if not exists public.menu_items (
  id          bigint generated always as identity primary key,
  name        text    not null,                -- the dish name, shown on the site
  description text,                            -- one short line under the name
  price       numeric(8, 2) not null,          -- in shekels, shown as ₪32
  category    text    not null,                -- סביחים, תוספות or שתייה
  available   boolean not null default true,   -- false hides the dish from the site
  image       text,                            -- a path like /dishes/sabich-classic.webp, or empty
  sort_order  integer not null default 0       -- the order inside the category
);

-- 2. Row Level Security: with RLS on, nobody reaches a row unless a policy allows it.
alter table public.menu_items enable row level security;

-- 3. Privileges. The site reads with the publishable key, which acts as the anon role
--    (or authenticated, for a signed-in visitor). Those two may only read.
--    Some projects grant every privilege on new tables automatically and some grant none,
--    so this sets the exact list either way.
revoke all on table public.menu_items from anon, authenticated;
grant select on table public.menu_items to anon, authenticated;

-- The secret key (server-side tools only, never the site) acts as service_role.
-- It skips RLS, but it still needs table privileges to change the menu.
grant select, insert, update, delete on table public.menu_items to service_role;

-- 4. The one policy: everyone may read the menu. There are no write policies,
--    so the publishable key can never change a price.
drop policy if exists "Anyone can read the menu" on public.menu_items;
create policy "Anyone can read the menu"
  on public.menu_items
  for select
  to anon, authenticated
  using (true);

-- 5. The price rule: every dish costs more than 0. The database itself refuses a price
--    of 0 or less, whatever writes it (Michal's form in n8n or the SQL Editor).
--    Postgres has no "add constraint if not exists", so drop it first to stay safe to run again.
alter table public.menu_items drop constraint if exists menu_items_price_positive;
alter table public.menu_items add constraint menu_items_price_positive check (price > 0);

-- 6. The change notice: when a dish's price changes, Supabase POSTs the old and the new row
--    (old_record and record) to an n8n workflow, which emails the owner.
--    Docs: https://supabase.com/docs/guides/database/webhooks
--    It stays commented out in this file, for two reasons:
--    - It needs the supabase_functions schema. If it is missing, turn on Database Webhooks once
--      in the dashboard (Integrations > Database Webhooks > Enable webhooks).
--    - The real n8n address stays out of this public repo, because anyone who has it
--      could send fake notices.
--    To apply it, replace <n8n webhook URL> with the workflow's Production URL from n8n
--    and run it in the SQL Editor. It is safe to run again.
--
-- drop trigger if exists menu_items_price_changed on public.menu_items;
-- create trigger menu_items_price_changed
-- after update of price on public.menu_items
-- for each row
-- when (old.price is distinct from new.price)
-- execute function supabase_functions.http_request(
--   '<n8n webhook URL>',
--   'POST',
--   '{"Content-Type":"application/json"}',
--   '{}',
--   '5000'
-- );
