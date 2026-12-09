import { createClient } from 'npm:@supabase/supabase-js@2';

const cors = {
  'Access-Control-Allow-Origin': Deno.env.get('PUBLIC_SITE_ORIGIN') ?? '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, 'Content-Type': 'application/json' },
});

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405);
  const url = Deno.env.get('SUPABASE_URL');
  const publishableKeys = JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS') ?? '{}');
  const secretKeys = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}');
  const anon = Deno.env.get('SUPABASE_ANON_KEY') ?? publishableKeys.default;
  const service = secretKeys.default ?? Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !anon || !service) return json({ error: 'Server configuration is incomplete' }, 500);
  const authorization = req.headers.get('Authorization') ?? '';
  if (!authorization.startsWith('Bearer ')) return json({ error: 'Authentication required' }, 401);

  const callerClient = createClient(url, anon, { global: { headers: { Authorization: authorization } } });
  const adminClient = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: { user }, error: authError } = await callerClient.auth.getUser();
  if (authError || !user) return json({ error: 'Session is invalid or expired' }, 401);
  const { data: caller, error: profileError } = await adminClient.from('profiles')
    .select('is_admin').eq('id', user.id).single();
  if (profileError || caller?.is_admin !== true) return json({ error: 'Administrator access required' }, 403);

  try {
    const body = await req.json();
    if (body.action === 'list') {
      const { data: profiles, error } = await adminClient.from('profiles')
        .select('id,username,is_admin,created_at').order('username');
      if (error) throw error;
      const users: Array<{ id: string; email?: string; banned_until?: string | null }> = [];
      for (let page = 1; page <= 20; page++) {
        const { data, error: listError } = await adminClient.auth.admin.listUsers({ page, perPage: 100 });
        if (listError) throw listError;
        users.push(...data.users);
        if (data.users.length < 100) break;
      }
      const byId = new Map(users.map((u) => [u.id, u]));
      return json({ users: (profiles ?? []).map((p) => {
        const authUser = byId.get(p.id);
        return { id: p.id, username: p.username, is_admin: p.is_admin,
          email: authUser?.email ?? null, disabled: !!authUser?.banned_until };
      }) });
    }

    const username = String(body.username ?? '').trim();
    if (!username || username.length > 24) return json({ error: 'Username non valido' }, 400);
    const { data: target, error: targetError } = await adminClient.from('profiles')
      .select('id,username').ilike('username', username).maybeSingle();
    if (targetError) throw targetError;
    if (!target) return json({ error: 'Account non trovato' }, 404);
    if (target.id === user.id) return json({ error: 'Questa azione non può essere applicata al tuo account' }, 400);

    if (body.action === 'reset') {
      const { data: targetUser, error: userError } = await adminClient.auth.admin.getUserById(target.id);
      if (userError) throw userError;
      if (!targetUser.user?.email) return json({ error: 'Account senza email di recupero' }, 400);
      const redirectTo = Deno.env.get('PUBLIC_SITE_URL');
      const { data, error } = await adminClient.auth.admin.generateLink({
        type: 'recovery', email: targetUser.user.email,
        ...(redirectTo ? { options: { redirectTo } } : {}),
      });
      if (error) throw error;
      return json({ username: target.username, action_link: data.properties.action_link,
        expires_in: data.properties.expires_in });
    }
    if (body.action === 'disable' || body.action === 'enable') {
      const { error } = await adminClient.auth.admin.updateUserById(target.id, {
        ban_duration: body.action === 'disable' ? '876000h' : 'none',
      });
      if (error) throw error;
      return json({ username: target.username, disabled: body.action === 'disable' });
    }
    return json({ error: 'Unsupported action' }, 400);
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : 'Admin operation failed' }, 400);
  }
});
