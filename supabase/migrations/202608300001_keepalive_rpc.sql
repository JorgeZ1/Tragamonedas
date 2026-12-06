-- Harmless database request used by the Cloudflare scheduled Worker.
-- Apply this migration in Supabase before deploying the Worker.
create or replace function public.app_keepalive()
returns text
language sql
stable
security invoker
set search_path = ''
as $$
  select 'ok'::text;
$$;

revoke all on function public.app_keepalive() from public;
grant execute on function public.app_keepalive() to anon, authenticated;
