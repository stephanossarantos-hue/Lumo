-- =====================================================================
-- Lumo — database schema, Row Level Security, triggers, storage
-- Run this whole file once in Supabase → SQL Editor → New query → Run.
-- It is safe to re-run on a fresh project; on an existing one, drop first.
-- =====================================================================

-- ---------- Tables ---------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique check (username ~ '^[a-z0-9_.]{3,24}$'),
  display_name text check (char_length(display_name) <= 50),
  bio text check (char_length(bio) <= 200),
  avatar_url text,
  follower_count int not null default 0,
  following_count int not null default 0,
  like_count int not null default 0,
  created_at timestamptz not null default now()
);

-- Birthdays live in their own table so they can never be read by other users.
create table public.private_profiles (
  id uuid primary key references public.profiles(id) on delete cascade,
  birthday date not null,
  created_at timestamptz not null default now()
);

create table public.sounds (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.profiles(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  audio_url text not null,
  created_at timestamptz not null default now()
);

create table public.videos (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.profiles(id) on delete cascade,
  caption text not null default '' check (char_length(caption) <= 150),
  description text not null default '' check (char_length(description) <= 2000),
  media_type text not null check (media_type in ('video', 'images')),
  video_url text,
  image_urls text[] not null default '{}',
  thumbnail_url text,
  sound_id uuid references public.sounds(id) on delete set null,
  like_count int not null default 0,
  comment_count int not null default 0,
  created_at timestamptz not null default now(),
  check (
    (media_type = 'video' and video_url is not null) or
    (media_type = 'images' and coalesce(array_length(image_urls, 1), 0) between 1 and 10)
  )
);
create index videos_created_idx on public.videos (created_at desc);
create index videos_creator_idx on public.videos (creator_id, created_at desc);
create index videos_sound_idx on public.videos (sound_id);

create table public.likes (
  user_id uuid not null references public.profiles(id) on delete cascade,
  video_id uuid not null references public.videos(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, video_id)
);
create index likes_video_idx on public.likes (video_id);

create table public.comments (
  id uuid primary key default gen_random_uuid(),
  video_id uuid not null references public.videos(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  parent_id uuid references public.comments(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 500),
  like_count int not null default 0,
  created_at timestamptz not null default now()
);
create index comments_video_idx on public.comments (video_id, created_at);
alter table public.comments replica identity full;

create table public.comment_likes (
  user_id uuid not null references public.profiles(id) on delete cascade,
  comment_id uuid not null references public.comments(id) on delete cascade,
  primary key (user_id, comment_id)
);

create table public.follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  following_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, following_id),
  check (follower_id <> following_id)
);
create index follows_following_idx on public.follows (following_id);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now()
);

create table public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  last_read_at timestamptz not null default now(),
  primary key (conversation_id, user_id)
);
create index conv_members_user_idx on public.conversation_members (user_id);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text not null default '' check (char_length(body) <= 2000),
  video_id uuid references public.videos(id) on delete set null,
  created_at timestamptz not null default now(),
  edited_at timestamptz,
  check (char_length(body) > 0 or video_id is not null)
);
create index messages_conv_idx on public.messages (conversation_id, created_at);
alter table public.messages replica identity full;

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in ('like', 'comment', 'reply', 'follow', 'message')),
  video_id uuid references public.videos(id) on delete cascade,
  comment_id uuid references public.comments(id) on delete cascade,
  conversation_id uuid references public.conversations(id) on delete cascade,
  read boolean not null default false,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

-- ---------- Helper functions -----------------------------------------
create or replace function public.is_member(conv uuid)
returns boolean language sql security definer stable set search_path = public as $$
  select exists (
    select 1 from public.conversation_members
    where conversation_id = conv and user_id = auth.uid()
  );
$$;

-- Create a profile automatically for every new auth user (Google or email).
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  base text;
  uname text;
begin
  base := lower(regexp_replace(split_part(coalesce(new.email, 'user'), '@', 1), '[^a-zA-Z0-9_.]', '', 'g'));
  if char_length(base) < 3 then base := base || 'user'; end if;
  base := left(base, 16);
  uname := base;
  while exists (select 1 from public.profiles where username = uname) loop
    uname := base || floor(random() * 10000)::int;
  end loop;
  insert into public.profiles (id, username, display_name, avatar_url)
  values (
    new.id, uname,
    left(coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name', base), 50),
    new.raw_user_meta_data->>'avatar_url'
  );
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Counters + notification triggers --------------------------
create or replace function public.on_like_change() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid;
begin
  if tg_op = 'INSERT' then
    update public.videos set like_count = like_count + 1 where id = new.video_id returning creator_id into owner;
    if owner is not null then
      update public.profiles set like_count = like_count + 1 where id = owner;
      if owner <> new.user_id then
        insert into public.notifications (user_id, actor_id, type, video_id) values (owner, new.user_id, 'like', new.video_id);
      end if;
    end if;
    return new;
  else
    update public.videos set like_count = greatest(like_count - 1, 0) where id = old.video_id returning creator_id into owner;
    if owner is not null then
      update public.profiles set like_count = greatest(like_count - 1, 0) where id = owner;
    end if;
    delete from public.notifications where type = 'like' and actor_id = old.user_id and video_id = old.video_id;
    return old;
  end if;
end $$;
create trigger likes_change after insert or delete on public.likes
  for each row execute function public.on_like_change();

create or replace function public.on_comment_change() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid; parent_author uuid;
begin
  if tg_op = 'INSERT' then
    update public.videos set comment_count = comment_count + 1 where id = new.video_id returning creator_id into owner;
    if new.parent_id is null then
      if owner is not null and owner <> new.user_id then
        insert into public.notifications (user_id, actor_id, type, video_id, comment_id)
        values (owner, new.user_id, 'comment', new.video_id, new.id);
      end if;
    else
      select user_id into parent_author from public.comments where id = new.parent_id;
      if parent_author is not null and parent_author <> new.user_id then
        insert into public.notifications (user_id, actor_id, type, video_id, comment_id)
        values (parent_author, new.user_id, 'reply', new.video_id, new.id);
      end if;
    end if;
    return new;
  else
    update public.videos set comment_count = greatest(comment_count - 1, 0) where id = old.video_id;
    return old;
  end if;
end $$;
create trigger comments_change after insert or delete on public.comments
  for each row execute function public.on_comment_change();

create or replace function public.on_comment_like_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    update public.comments set like_count = like_count + 1 where id = new.comment_id;
    return new;
  else
    update public.comments set like_count = greatest(like_count - 1, 0) where id = old.comment_id;
    return old;
  end if;
end $$;
create trigger comment_likes_change after insert or delete on public.comment_likes
  for each row execute function public.on_comment_like_change();

create or replace function public.on_follow_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    update public.profiles set follower_count = follower_count + 1 where id = new.following_id;
    update public.profiles set following_count = following_count + 1 where id = new.follower_id;
    insert into public.notifications (user_id, actor_id, type) values (new.following_id, new.follower_id, 'follow');
    return new;
  else
    update public.profiles set follower_count = greatest(follower_count - 1, 0) where id = old.following_id;
    update public.profiles set following_count = greatest(following_count - 1, 0) where id = old.follower_id;
    delete from public.notifications where type = 'follow' and actor_id = old.follower_id and user_id = old.following_id;
    return old;
  end if;
end $$;
create trigger follows_change after insert or delete on public.follows
  for each row execute function public.on_follow_change();

create or replace function public.on_message_insert() returns trigger
language plpgsql security definer set search_path = public as $$
declare m record;
begin
  for m in select user_id from public.conversation_members
           where conversation_id = new.conversation_id and user_id <> new.sender_id loop
    delete from public.notifications
      where user_id = m.user_id and conversation_id = new.conversation_id and type = 'message' and read = false;
    insert into public.notifications (user_id, actor_id, type, conversation_id)
    values (m.user_id, new.sender_id, 'message', new.conversation_id);
  end loop;
  return new;
end $$;
create trigger messages_insert after insert on public.messages
  for each row execute function public.on_message_insert();

-- ---------- RPC: conversations ---------------------------------------
create or replace function public.start_conversation(other uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare cid uuid;
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  if other = auth.uid() then raise exception 'You cannot message yourself'; end if;
  select a.conversation_id into cid
    from public.conversation_members a
    join public.conversation_members b on a.conversation_id = b.conversation_id
    where a.user_id = auth.uid() and b.user_id = other
    limit 1;
  if cid is null then
    insert into public.conversations default values returning id into cid;
    insert into public.conversation_members (conversation_id, user_id)
    values (cid, auth.uid()), (cid, other);
  end if;
  return cid;
end $$;

create or replace function public.get_my_conversations()
returns table (
  conversation_id uuid, other_id uuid, username text, display_name text, avatar_url text,
  last_body text, last_has_video boolean, last_at timestamptz, unread_count bigint
) language sql security definer stable set search_path = public as $$
  select c.id, p.id, p.username, p.display_name, p.avatar_url,
         lm.body, (lm.video_id is not null), coalesce(lm.created_at, c.created_at),
         (select count(*) from public.messages m
           where m.conversation_id = c.id and m.sender_id <> auth.uid() and m.created_at > me.last_read_at)
  from public.conversation_members me
  join public.conversations c on c.id = me.conversation_id
  join public.conversation_members o on o.conversation_id = c.id and o.user_id <> auth.uid()
  join public.profiles p on p.id = o.user_id
  left join lateral (
    select m2.body, m2.video_id, m2.created_at from public.messages m2
    where m2.conversation_id = c.id order by m2.created_at desc limit 1
  ) lm on true
  where me.user_id = auth.uid()
  order by 8 desc;
$$;

-- ---------- Row Level Security ----------------------------------------
alter table public.profiles enable row level security;
alter table public.private_profiles enable row level security;
alter table public.sounds enable row level security;
alter table public.videos enable row level security;
alter table public.likes enable row level security;
alter table public.comments enable row level security;
alter table public.comment_likes enable row level security;
alter table public.follows enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.notifications enable row level security;

-- profiles: everyone signed in can read; you can edit only your own safe columns
create policy "profiles readable" on public.profiles for select to authenticated using (true);
create policy "profiles update own" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
revoke update on public.profiles from authenticated, anon;
grant update (username, display_name, bio, avatar_url) on public.profiles to authenticated;

-- private birthday: only the owner, and must be 13+
create policy "birthday select own" on public.private_profiles for select to authenticated using (id = auth.uid());
create policy "birthday insert own" on public.private_profiles for insert to authenticated
  with check (id = auth.uid() and birthday <= (current_date - interval '13 years'));
create policy "birthday update own" on public.private_profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid() and birthday <= (current_date - interval '13 years'));

-- sounds
create policy "sounds readable" on public.sounds for select to authenticated using (true);
create policy "sounds insert own" on public.sounds for insert to authenticated with check (creator_id = auth.uid());
create policy "sounds delete own" on public.sounds for delete to authenticated using (creator_id = auth.uid());

-- videos (counters can only be changed by triggers)
create policy "videos readable" on public.videos for select to authenticated using (true);
create policy "videos insert own" on public.videos for insert to authenticated with check (creator_id = auth.uid());
create policy "videos update own" on public.videos for update to authenticated using (creator_id = auth.uid()) with check (creator_id = auth.uid());
create policy "videos delete own" on public.videos for delete to authenticated using (creator_id = auth.uid());
revoke update on public.videos from authenticated, anon;
grant update (caption, description, thumbnail_url) on public.videos to authenticated;

-- likes / comment likes
create policy "likes readable" on public.likes for select to authenticated using (true);
create policy "likes insert own" on public.likes for insert to authenticated with check (user_id = auth.uid());
create policy "likes delete own" on public.likes for delete to authenticated using (user_id = auth.uid());
create policy "clikes readable" on public.comment_likes for select to authenticated using (true);
create policy "clikes insert own" on public.comment_likes for insert to authenticated with check (user_id = auth.uid());
create policy "clikes delete own" on public.comment_likes for delete to authenticated using (user_id = auth.uid());

-- comments
create policy "comments readable" on public.comments for select to authenticated using (true);
create policy "comments insert own" on public.comments for insert to authenticated with check (user_id = auth.uid());
create policy "comments delete own" on public.comments for delete to authenticated using (user_id = auth.uid());

-- follows
create policy "follows readable" on public.follows for select to authenticated using (true);
create policy "follows insert own" on public.follows for insert to authenticated with check (follower_id = auth.uid());
create policy "follows delete own" on public.follows for delete to authenticated using (follower_id = auth.uid());

-- conversations: members only (conversations are created through start_conversation())
create policy "conversations members" on public.conversations for select to authenticated using (public.is_member(id));
create policy "members read" on public.conversation_members for select to authenticated using (public.is_member(conversation_id));
create policy "members update own" on public.conversation_members for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
revoke update on public.conversation_members from authenticated, anon;
grant update (last_read_at) on public.conversation_members to authenticated;

-- messages: members read; you can send/edit/delete only your own
create policy "messages read" on public.messages for select to authenticated using (public.is_member(conversation_id));
create policy "messages insert" on public.messages for insert to authenticated
  with check (sender_id = auth.uid() and public.is_member(conversation_id));
create policy "messages update own" on public.messages for update to authenticated using (sender_id = auth.uid()) with check (sender_id = auth.uid());
create policy "messages delete own" on public.messages for delete to authenticated using (sender_id = auth.uid());
revoke update on public.messages from authenticated, anon;
grant update (body, edited_at) on public.messages to authenticated;

-- notifications: only the recipient (rows are created by triggers)
create policy "notifications read own" on public.notifications for select to authenticated using (user_id = auth.uid());
create policy "notifications update own" on public.notifications for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "notifications delete own" on public.notifications for delete to authenticated using (user_id = auth.uid());
revoke update on public.notifications from authenticated, anon;
grant update (read) on public.notifications to authenticated;

-- ---------- Realtime ---------------------------------------------------
do $$ begin alter publication supabase_realtime add table public.messages; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.notifications; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.comments; exception when duplicate_object then null; end $$;

-- ---------- Storage ----------------------------------------------------
-- Files are stored under a folder named after the uploader's user id: <user_id>/<file>
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('avatars', 'avatars', true, 5242880, array['image/jpeg','image/png','image/webp','image/gif']),
  ('media',   'media',   true, 52428800, array['video/mp4','video/webm','video/quicktime','image/jpeg','image/png','image/webp','image/gif']),
  ('sounds',  'sounds',  true, 20971520, array['audio/mpeg','audio/mp4','audio/aac','audio/x-m4a','audio/wav','audio/x-wav','audio/webm','audio/ogg'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create policy "public read lumo files" on storage.objects for select
  using (bucket_id in ('avatars', 'media', 'sounds'));
create policy "upload to own folder" on storage.objects for insert to authenticated
  with check (bucket_id in ('avatars', 'media', 'sounds') and (storage.foldername(name))[1] = auth.uid()::text);
create policy "delete own files" on storage.objects for delete to authenticated
  using (bucket_id in ('avatars', 'media', 'sounds') and (storage.foldername(name))[1] = auth.uid()::text);
