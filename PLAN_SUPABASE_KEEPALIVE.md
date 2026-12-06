# Plan e implementación: Supabase Keepalive

## Objetivo

Evitar que el proyecto Free de Supabase sea pausado por inactividad. El plan
Free evalúa actividad durante una ventana de siete días; este Worker hace una
consulta de base de datos diaria.

## Arquitectura

```text
Cloudflare Cron (diario)
  -> Worker tragamonedas-supabase-keepalive
  -> POST /rest/v1/rpc/app_keepalive
  -> Supabase Postgres
```

- La función SQL sólo devuelve `ok`; no lee datos de jugadores ni modifica
  fichas, perfiles o estadísticas.
- La URL y la clave pública se guardan como secretos de Cloudflare, nunca en
  Flutter, Git o archivos de configuración.
- El Worker no expone un endpoint HTTP de activación: sólo responde al cron.

## Sprint K1 — Base de datos

1. Aplicar `supabase/migrations/202608300001_keepalive_rpc.sql` desde SQL
   Editor o mediante Supabase CLI.
2. Confirmar que `select public.app_keepalive();` devuelve `ok`.

## Sprint K2 — Cloudflare

Desde la carpeta `supabase-keepalive`, configurar estos secretos:

```powershell
npx wrangler secret put SUPABASE_URL
npx wrangler secret put SUPABASE_PUBLISHABLE_KEY
```

Después desplegar:

```powershell
npx wrangler deploy
```

El cron queda programado diariamente a las 09:17, hora de Ciudad de México
(15:17 UTC).

## Sprint K3 — Validación y seguimiento

1. Ejecutar una prueba programada con Wrangler.
2. Revisar que el log diga `Supabase keepalive completed.`
3. Revisar los logs una semana después. Si no hay errores, el proyecto debe
   seguir activo incluso sin abrir el juego.

## Límites

- Esto mitiga la pausa por inactividad en Free; Pro es la única garantía de
  Supabase contra esa pausa.
- Si Supabase cambia sus criterios de actividad, se debe seguir su política
  vigente y revisar los logs del Worker.
