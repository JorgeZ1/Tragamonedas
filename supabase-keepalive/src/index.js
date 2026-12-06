const keepAlivePath = '/rest/v1/rpc/app_keepalive';

export default {
  async scheduled(_event, env, ctx) {
    ctx.waitUntil(pingSupabase(env));
  },

  async fetch() {
    return new Response('Not found', { status: 404 });
  },
};

async function pingSupabase(env) {
  const baseUrl = env.SUPABASE_URL?.replace(/\/$/, '');
  const key = env.SUPABASE_PUBLISHABLE_KEY;
  if (!baseUrl || !key) {
    throw new Error('Supabase keepalive secrets are not configured.');
  }

  const response = await fetch(`${baseUrl}${keepAlivePath}`, {
    method: 'POST',
    headers: {
      apikey: key,
      Authorization: `Bearer ${key}`,
      'Content-Type': 'application/json',
    },
    body: '{}',
  });

  if (!response.ok) {
    throw new Error(`Supabase keepalive failed with HTTP ${response.status}.`);
  }

  console.log('Supabase keepalive completed.');
}
