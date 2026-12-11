-- Quadri MVP: una "mesa" (bill) con sus productos, quién está en la mesa y
-- quién marcó qué. Todo se sincroniza en vivo con Supabase Realtime.

create table public.bills (
  id            uuid primary key default gen_random_uuid(),
  code          text not null unique,          -- código corto para el link / QR
  establishment text,
  currency      text not null default 'MXN',
  tip_percent   numeric not null default 10,   -- 0, 10, 15...
  tax           numeric not null default 0,    -- impuesto que se suma aparte (0 si ya viene incluido)
  total         numeric not null default 0,    -- total impreso en el ticket
  created_at    timestamptz not null default now()
);

create table public.items (
  id         uuid primary key default gen_random_uuid(),
  bill_id    uuid not null references public.bills(id) on delete cascade,
  name       text not null,
  quantity   int not null default 1,
  line_total numeric not null,                 -- importe de la línea (puede ser negativo si es descuento)
  position   int not null default 0
);
create index items_bill_id_idx on public.items(bill_id);

-- El id lo genera el cliente y se guarda en localStorage (sin cuentas).
create table public.participants (
  id         uuid primary key,
  bill_id    uuid not null references public.bills(id) on delete cascade,
  name       text not null,
  color      text not null,
  created_at timestamptz not null default now()
);
create index participants_bill_id_idx on public.participants(bill_id);

-- Si varias personas marcan el mismo producto, se divide en partes iguales.
create table public.claims (
  item_id        uuid not null references public.items(id) on delete cascade,
  participant_id uuid not null references public.participants(id) on delete cascade,
  bill_id        uuid not null references public.bills(id) on delete cascade,
  created_at     timestamptz not null default now(),
  primary key (item_id, participant_id)
);
create index claims_bill_id_idx on public.claims(bill_id);

-- ATAJO DE HACKATÓN: sin login, cualquiera con la anon key puede leer/escribir.
-- La "seguridad" es que el código de la mesa no se adivina fácil.
-- Antes de producción: auth anónima + políticas por participante.
alter table public.bills        enable row level security;
alter table public.items        enable row level security;
alter table public.participants enable row level security;
alter table public.claims       enable row level security;

create policy "hackathon_open" on public.bills        for all to anon, authenticated using (true) with check (true);
create policy "hackathon_open" on public.items        for all to anon, authenticated using (true) with check (true);
create policy "hackathon_open" on public.participants for all to anon, authenticated using (true) with check (true);
create policy "hackathon_open" on public.claims       for all to anon, authenticated using (true) with check (true);

-- Para que los DELETE de claims lleguen por Realtime con bill_id incluido.
alter table public.claims replica identity full;

alter publication supabase_realtime add table public.bills, public.items, public.participants, public.claims;
