-- Removes every seed user (seedN@seed.invalid) created by seed_100_users.sql and their data.
-- Run it in the Supabase SQL editor. Child rows are deleted explicitly first, so it works even
-- if some foreign key to auth.users is not ON DELETE CASCADE.

begin;

create temp table seed_ids on commit drop as
select id from auth.users where email like 'seed%@seed.invalid';

delete from public.follows where follower_id in (select id from seed_ids) or following_id in (select id from seed_ids);
delete from public.follow_requests where requester_id in (select id from seed_ids) or target_id in (select id from seed_ids);
delete from public.dismissed_suggestions where user_id in (select id from seed_ids) or dismissed_id in (select id from seed_ids);
delete from public.pets where user_id in (select id from seed_ids);
delete from public.user_profiles where user_id in (select id from seed_ids);
delete from auth.identities where user_id in (select id from seed_ids);
delete from auth.users where id in (select id from seed_ids);

select count(*) as seed_users_left from auth.users where email like 'seed%@seed.invalid';

commit;
