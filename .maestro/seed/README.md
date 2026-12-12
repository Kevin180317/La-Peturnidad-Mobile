# Seed-user flows (local only, write to the live Supabase)

Use the 100 seed users (`supabase/seed/seed_100_users.sql`). Password file: `~/Downloads/seed_users.txt`.
Seed names are unique (first+last) after re-running the seed SQL (it renames existing seed profiles). Flows still open profiles by id (`lapeturnidad://perfil/<uuid>`): faster than search.
`n % 5 == 0` are private (seed5, seed10, ...).

Get ids (SQL editor):

    select substring(email from 'seed(\d+)@')::int n, id from auth.users
    where email in ('seed2@seed.invalid','seed5@seed.invalid');

Run from repo root:

    maestro test -e SEED_EMAIL=seed1@seed.invalid -e SEED_PASSWORD='...' -e PUBLIC_ID=<seed2 uuid> .maestro/seed/01-follow-public.yaml
    maestro test -e SEED_EMAIL=seed1@seed.invalid -e SEED_PASSWORD='...' -e SEED_FIRST_NAME=María \
      -e PRIVATE_EMAIL=seed5@seed.invalid -e PRIVATE_PASSWORD='...' -e PRIVATE_ID=<seed5 uuid> .maestro/seed/02-follow-request-private.yaml
    maestro test -e SEED_EMAIL=seed1@seed.invalid -e SEED_PASSWORD='...' .maestro/seed/03-suggested-users.yaml

- `01`, `02` restore state (viewer ends not following). `SEED_FIRST_NAME` = first name of the requester (seed1 María, seed2 José, seed3 Juan, seed4 Guadalupe).
- `03` does not restore: undo with `delete from dismissed_suggestions where user_id = '<uuid>';` and unfollow from the profile.
- Not run yet; selectors copied from `followers/` flows.
