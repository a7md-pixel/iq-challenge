-- IQ CHALLENGE backend schema (run in Supabase SQL Editor)
create extension if not exists pgcrypto;
create table if not exists public.profiles(
 id uuid primary key references auth.users(id) on delete cascade,
 username text unique not null check(length(username) between 3 and 24),
 avatar_url text,
 created_at timestamptz not null default now()
);
create table if not exists public.questions(
 id uuid primary key default gen_random_uuid(),
 prompt text not null,
 options jsonb not null,
 answer_index int not null,
 category text not null,
 difficulty text not null,
 active boolean not null default true
);
create table if not exists public.friend_challenges(
 id uuid primary key default gen_random_uuid(),
 code text unique not null default upper(substr(encode(gen_random_bytes(8),'hex'),1,8)),
 creator uuid not null references auth.users(id),
 question_ids uuid[] not null,
 status text not null default 'open' check(status in ('open','active','complete','expired')),
 created_at timestamptz not null default now(),
 expires_at timestamptz not null default now()+interval '7 days'
);
create table if not exists public.challenge_players(
 challenge_id uuid references public.friend_challenges(id) on delete cascade,
 user_id uuid references auth.users(id) on delete cascade,
 score int not null default 0,
 correct_count int not null default 0,
 elapsed_seconds int,
 completed_at timestamptz,
 primary key(challenge_id,user_id)
);
create table if not exists public.daily_challenges(
 challenge_date date primary key,
 question_ids uuid[] not null,
 created_at timestamptz not null default now()
);
create table if not exists public.daily_attempts(
 user_id uuid references auth.users(id) on delete cascade,
 challenge_date date not null references public.daily_challenges(challenge_date),
 score int not null,
 correct_count int not null,
 completed_at timestamptz not null default now(),
 primary key(user_id,challenge_date)
);
create table if not exists public.weekly_scores(
 week_start date not null,
 user_id uuid references auth.users(id) on delete cascade,
 points int not null default 0,
 wins int not null default 0,
 completed_challenges int not null default 0,
 primary key(week_start,user_id)
);
create table if not exists public.weekly_archive(
 week_start date not null,
 user_id uuid not null,
 username text not null,
 points int not null,
 wins int not null,
 rank int not null,
 archived_at timestamptz not null default now(),
 primary key(week_start,user_id)
);
alter table public.profiles enable row level security;
alter table public.questions enable row level security;
alter table public.friend_challenges enable row level security;
alter table public.challenge_players enable row level security;
alter table public.daily_challenges enable row level security;
alter table public.daily_attempts enable row level security;
alter table public.weekly_scores enable row level security;
alter table public.weekly_archive enable row level security;
create policy "profiles readable" on public.profiles for select using(true);
create policy "users update own profile" on public.profiles for update using(auth.uid()=id);
create policy "users insert own profile" on public.profiles for insert with check(auth.uid()=id);
create policy "active question prompts readable" on public.questions for select using(active=true);
create policy "challenge participants readable" on public.friend_challenges for select using(auth.uid()=creator or exists(select 1 from public.challenge_players p where p.challenge_id=id and p.user_id=auth.uid()));
create policy "creator creates challenge" on public.friend_challenges for insert with check(auth.uid()=creator);
create policy "players read challenge scores" on public.challenge_players for select using(auth.uid()=user_id or exists(select 1 from public.friend_challenges c where c.id=challenge_id and c.creator=auth.uid()));
create policy "own daily attempt readable" on public.daily_attempts for select using(auth.uid()=user_id);
create policy "weekly leaderboard readable" on public.weekly_scores for select using(true);
create policy "weekly archive readable" on public.weekly_archive for select using(true);
-- IMPORTANT: Never expose answer_index to clients in production.
-- Move question delivery and score submission to Edge Functions / security-definer RPC.
-- This schema is a starter backend and must be hardened before public release.
