-- Seed: 100 test users for the "suggested users" recommender (docs/RECOMENDADOR_USUARIOS.md).
--
-- Run it in the Supabase SQL editor (it runs as postgres, so RLS does not apply).
-- Idempotent: users that already exist (same email) are skipped; running it twice does not duplicate.
-- Everything runs in one transaction: if any trigger rejects a row, nothing is created.
--
-- What it creates:
--   * 100 users seed1@seed.invalid .. seed100@seed.invalid, email already confirmed.
--     Each one gets a RANDOM password: nobody can log in with them (they only exist as data).
--   * Profiles in 10 Tijuana colonias (10 users each, names taken from assets/colonias.json so the
--     exact-match neighbour alerts work), E.164 phone +52664000XXXX, age 19-65, terms accepted,
--     20 % private.
--   * 0-3 pets each (perro/gato, pequeño/mediano/grande), no photos.
--   * 5-25 follows each (~1500 in total): up to 70 % inside their own colonia (each colonia only has 9
--     neighbours, so it ends up ~50 % overall) and the rest to "popular" seed users.
--     Popular = seed users 1..20 (two per colonia).
--     Seed users ONLY follow seed users: real accounts receive no follows and no notifications.
--
-- Remove everything: supabase/seed/delete_seed_users.sql

begin;

select setseed(0.42); -- same data on every run

-- 1. Auth users ------------------------------------------------------------
create temp table seed_users on commit drop as
select
  n,
  gen_random_uuid() as id,
  'seed' || n || '@seed.invalid' as email
from generate_series(1, 100) as n
where not exists (select 1 from auth.users u where u.email = 'seed' || n || '@seed.invalid');

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, email_change, email_change_token_new, recovery_token
)
select
  '00000000-0000-0000-0000-000000000000', id, 'authenticated', 'authenticated', email,
  extensions.crypt(gen_random_uuid()::text, extensions.gen_salt('bf')), now(),
  '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now(),
  '', '', '', ''
from seed_users;

insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
select
  gen_random_uuid(), id, id::text,
  jsonb_build_object('sub', id::text, 'email', email, 'email_verified', true),
  'email', now(), now(), now()
from seed_users;

-- 2. Profiles -------------------------------------------------------------
-- All seed users (new and from a previous run), with their position 1..100.
create temp table all_seed on commit drop as
select u.id, substring(u.email from 'seed(\d+)@')::int as n
from auth.users u
where u.email like 'seed%@seed.invalid';

with colonias(idx, cp, colonia) as (
  values
    (0, '22000', 'Zona Centro'),
    (1, '22030', 'La Remosa'),
    (2, '22054', 'Roma'),
    (3, '22106', 'Alicia Carrillo'),
    (4, '22114', 'INFONAVIT La Mesa'),
    (5, '22117', 'Chapultepec California'),
    (6, '22163', 'Hacienda Las Delicias'),
    (7, '22200', 'Jardín Dorado'),
    (8, '22205', 'Villa Fontana XIII'),
    (9, '22214', 'Mesetas del Guaycura')
),
first_names as (
  select array['María','José','Juan','Guadalupe','Luis','Ana','Carlos','Sofía','Miguel','Fernanda',
               'Jorge','Valeria','Ricardo','Daniela','Alejandro','Paola','Eduardo','Andrea','Roberto','Karla'] as a
),
last_names as (
  select array['Hernández','García','Martínez','López','González','Pérez','Rodríguez','Sánchez','Ramírez','Cruz',
               'Flores','Gómez','Morales','Vázquez','Reyes','Jiménez','Torres','Díaz','Gutiérrez','Ruiz'] as a
)
insert into public.user_profiles (
  user_id, first_name, last_name, phone, birth_date, postal_code, address, city,
  role, is_private, terms_accepted_at
)
select
  s.id,
  fn.a[1 + (s.n - 1) % 20], -- first x last is unique for n = 1..100
  ln.a[1 + ((s.n - 1) / 20) * 4 + ((s.n - 1) % 20) % 4],
  '+52664' || lpad((1000000 + s.n)::text, 7, '0'),
  (current_date - make_interval(years => 19 + (s.n * 11) % 47, days => (s.n * 37) % 365))::date,
  c.cp,
  c.colonia,
  'Tijuana',
  'user',
  s.n % 5 = 0, -- 20 % private
  now()
from all_seed s
join colonias c on c.idx = (s.n - 1) % 10
cross join first_names fn
cross join last_names ln
-- re-running also renames profiles created by an older version of this seed (names used to repeat)
on conflict (user_id) do update set first_name = excluded.first_name, last_name = excluded.last_name;

-- 3. Pets (only for users that still have none, so re-runs do not add more) --
with pet_names as (
  select array['Luna','Max','Rocky','Canela','Toby','Nala','Simba','Coco','Bruno','Kira',
               'Chispa','Manchas','Pelusa','Firulais','Lola','Thor','Mía','Oso','Pirata','Galleta'] as a
),
colors as (
  select array['Café','Negro','Blanco','Gris','Dorado','Atigrado','Blanco con negro','Café con blanco'] as a
),
plan as (
  select s.id, s.n, gs.k
  from all_seed s
  cross join lateral generate_series(1, (s.n * 3) % 4) as gs(k) -- 0..3 pets
  where not exists (select 1 from public.pets p where p.user_id = s.id)
)
insert into public.pets (user_id, name, type, size, color, features)
select
  p.id,
  pn.a[1 + (p.n * 5 + p.k * 3) % 20],
  case when (p.n + p.k) % 3 = 0 then 'gato' else 'perro' end,
  (array['pequeño','mediano','grande'])[1 + (p.n + p.k) % 3],
  c.a[1 + (p.n + p.k * 2) % 8],
  'Mascota de prueba'
from plan p
cross join pet_names pn
cross join colors c;

-- 4. Follows ---------------------------------------------------------------
-- Popular = seed users 1..20 (two per colonia). Each user follows 5..25 others.
with targets as (
  select
    f.id as follower_id,
    t.id as following_id,
    row_number() over (
      partition by f.id
      order by (case when (t.n - 1) % 10 = (f.n - 1) % 10 then 0 else 1 end), random()
    ) as rank_same,
    (t.n - 1) % 10 = (f.n - 1) % 10 as same_colonia,
    t.n <= 20 as popular,
    5 + (f.n * 8) % 21 as total
  from all_seed f
  join all_seed t on t.id <> f.id
),
picked as (
  -- ~70 % from the own colonia (max 9 neighbours exist), the rest from the popular ones
  select follower_id, following_id from targets
  where same_colonia and rank_same <= round(total * 0.7)
  union
  select follower_id, following_id from (
    select follower_id, following_id, total,
           row_number() over (partition by follower_id order by random()) as r
    from targets
    where popular and not same_colonia
  ) p
  where r <= total - least(9, round(total * 0.7))
)
insert into public.follows (follower_id, following_id)
select follower_id, following_id
from picked
where not exists (
  select 1 from public.follows x
  where x.follower_id = picked.follower_id and x.following_id = picked.following_id
);

-- 5. Summary ---------------------------------------------------------------
select
  (select count(*) from all_seed) as seed_users,
  (select count(*) from public.user_profiles p join all_seed s on s.id = p.user_id) as profiles,
  (select count(*) from public.user_profiles p join all_seed s on s.id = p.user_id where p.is_private) as private_profiles,
  (select count(*) from public.pets p join all_seed s on s.id = p.user_id) as pets,
  (select count(*) from public.follows f join all_seed s on s.id = f.follower_id) as follows;

commit;
