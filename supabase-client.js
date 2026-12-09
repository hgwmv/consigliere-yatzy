/* Supabase adapter. Only the publishable key is used in the browser. */
(function (root) {
  'use strict';
  let client = null;
  let currentProfile = null;
  let config = null;

  function init(cfg) {
    if (!root.supabase?.createClient) throw new Error('Supabase JS non caricato.');
    if (!cfg?.url || !cfg?.anonKey) throw new Error('Configura URL e publishable key in supabase-config.js.');
    config = cfg;
    client = root.supabase.createClient(cfg.url, cfg.anonKey, {
      auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
    });
    return client;
  }
  const db = () => { if (!client) throw new Error('Supabase non inizializzato.'); return client; };
  const check = ({ data, error }) => { if (error) throw error; return data; };

  async function profile() {
    const { data: { user }, error: authError } = await db().auth.getUser();
    if (authError) throw authError;
    if (!user) { currentProfile = null; return null; }
    const data = check(await db().from('profiles').select('id,username,is_admin,created_at').eq('id', user.id).single());
    currentProfile = data;
    return data;
  }
  async function session() { return check(await db().auth.getSession()).session; }
  async function signUp({ email, password, username }) {
    const name = String(username || '').trim();
    if (!/^[\p{L}\p{N}_ -]{2,24}$/u.test(name)) throw new Error('Username: usa da 2 a 24 lettere, numeri, spazi, trattini o underscore.');
    if (!String(email || '').trim()) throw new Error('Inserisci la tua email.');
    if (String(password || '').length < 8) throw new Error('La password deve contenere almeno 8 caratteri.');
    const data = check(await db().auth.signUp({ email: String(email).trim(), password,
      options: { data: { username: name } } }));
    if (data.session) await profile();
    return data;
  }
  async function signIn(email, password) {
    const data = check(await db().auth.signInWithPassword({ email: String(email).trim(), password }));
    await profile();
    return data;
  }
  async function signOut() { check(await db().auth.signOut()); currentProfile = null; }
  async function updatePassword(password) {
    if (String(password || '').length < 8) throw new Error('La password deve contenere almeno 8 caratteri.');
    check(await db().auth.updateUser({ password }));
  }

  function roomCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    const bytes = new Uint8Array(6); root.crypto.getRandomValues(bytes);
    return Array.from(bytes, b => alphabet[b % alphabet.length]).join('');
  }
  async function createRoom({ code = roomCode(), variant='casa', freePlay=false, sameDice=true, seriesSize=3 } = {}) {
    const me = currentProfile || await profile();
    if (!me) throw new Error('Accedi prima di creare una stanza.');
    return check(await db().rpc('create_yatzy_room', { p_code: code, p_variant: variant,
      p_free_play: !!freePlay, p_same_dice: !!sameDice, p_series_size: Number(seriesSize) }));
  }
  async function joinRoom(code) {
    const me = currentProfile || await profile();
    if (!me) throw new Error('Accedi prima di entrare in una stanza.');
    return check(await db().rpc('join_yatzy_room', { p_code: String(code).trim().toUpperCase() }));
  }
  async function saveMyState(gameId, scorecard, liveState, result = null) {
    const me = currentProfile || await profile();
    if (!me) throw new Error('Sessione non valida.');
    return check(await db().rpc('submit_yatzy_state', { p_game_id: gameId,
      p_scorecard: scorecard, p_live_state: liveState, p_result: result }));
  }
  async function rollDice(gameId, held) {
    const me = currentProfile || await profile();
    if (!me) throw new Error('Sessione non valida.');
    return check(await db().rpc('roll_yatzy_dice', { p_game_id: gameId, p_held: held }));
  }
  async function startNextMatch(gameId) {
    return check(await db().rpc('start_next_yatzy_match', { p_game_id: gameId }));
  }
  function watchRoom(gameId, callback) {
    const channel = db().channel('yatzy-room-' + gameId)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'games', filter: 'id=eq.' + gameId }, callback)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'game_players', filter: 'game_id=eq.' + gameId }, callback)
      .on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'game_events', filter: 'game_id=eq.' + gameId }, callback)
      .subscribe();
    return () => db().removeChannel(channel);
  }
  async function roomSnapshot(gameId) {
    const [game, players, results] = await Promise.all([
      db().from('games').select('*').eq('id', gameId).single(),
      db().from('game_players').select('*').eq('game_id', gameId).order('seat'),
      db().from('game_results').select('*').eq('game_id', gameId).order('game_no')
    ]);
    return { game: check(game), players: check(players), results: check(results) };
  }
  async function gameByCode(code) {
    return check(await db().from('games').select('*').eq('code', String(code).trim().toUpperCase()).single());
  }
  async function history(limit = 100) { return check(await db().rpc('my_yatzy_history', { p_limit: limit })) || []; }
  async function admin(action, payload = {}) {
    const { data: { session: active }, error } = await db().auth.getSession();
    if (error) throw error;
    if (!active?.access_token) throw new Error('Accedi come amministratore.');
    const response = await fetch(config.url.replace(/\/$/, '') + '/functions/v1/yatzy-admin', {
      method: 'POST', headers: { 'Content-Type': 'application/json', apikey: config.anonKey,
        Authorization: 'Bearer ' + active.access_token }, body: JSON.stringify({ action, ...payload })
    });
    const body = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(body.error || 'Operazione amministrativa non riuscita.');
    return body;
  }

  root.YatzyCloud = { init, profile, session, signUp, signIn, signOut, updatePassword,
    createRoom, joinRoom, saveMyState, rollDice, startNextMatch, watchRoom, roomSnapshot, gameByCode, history, admin,
    get client() { return client; }, get currentProfile() { return currentProfile; } };
})(window);
