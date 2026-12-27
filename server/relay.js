// MaxCraft relay: knows nothing about the game. It keeps rooms of up to three people, forwards their messages and
// picks the host, the client that counts the match. If the host leaves or falls silent, another one takes over.
//
//   PORT=8096 HOST=127.0.0.1 node relay.js
//   wss://maxims.top/maxcraft-ws?room=1234&uid=<installation>&name=<player>&os=<platform>&v=<version>[&new=1][&re=1]
//
// Text frames are for the relay itself (JSON), binary frames are for the players: the first 4 bytes (int32 LE) are
// the receiver, 0 means everybody else, and arrive with the id of the sender in the same place.
const { WebSocketServer } = require('ws');

const PORT = Number(process.env.PORT) || 8096;
const HOST = process.env.HOST || '127.0.0.1';
const SEATS = 3;
const MAX_ROOMS = 300;
const STALE_MS = 3500;                 // a silent host loses the role, if somebody else is awake
const DEAD_MS = 30000;                 // a silent client is disconnected
const LAG = Number(process.env.LAG) || 0;      // tests: late by LAG to 2*LAG ms, in order
const BYTES_PER_10S = 4 * 1024 * 1024;

const rooms = new Map();               // code -> { clients: Map<id, client>, host, epoch, family }
let nextId = 1;
const wss = new WebSocketServer({ port: PORT, host: HOST, maxPayload: 1024 * 1024 });

const say = (c, obj) => { if (c.ws.readyState === c.ws.OPEN) c.ws.send(JSON.stringify(obj)); };
const sayAll = (room, obj, except) => { for (const c of room.clients.values()) if (c !== except) say(c, obj); };
const clean = (s, n) => (s || '').replace(/[\x00-\x1f"<>\\]/g, '').trim().slice(0, n);

// Versions from 0.6.0 on play together, whatever comes after them: such updates must not change the rules or the messages.
// The older ones had other rules, so each of them meets only itself.
function family(v) {
  const [a, b] = v.split('.').map(Number);
  return a > 0 || b >= 6 ? '0.6+' : v;
}

// What it runs on: the client says, a browser is told apart by its user agent. Clients before 0.6.1 say nothing.
function platform(os, ua) {
  if (os && os !== 'Web') return os.replace(/\s/g, '');
  if (/Android/i.test(ua)) return 'Web/Android';
  if (/iPhone|iPad|iPod/i.test(ua)) return 'Web/iOS';
  if (/Windows/i.test(ua)) return 'Web/Windows';
  if (/Macintosh/i.test(ua)) return 'Web/Mac';
  if (/Linux|CrOS/i.test(ua)) return 'Web/Linux';
  return os || /Mozilla/i.test(ua) ? 'Web' : 'App';
}

function duration(ms) {
  const s = Math.round(ms / 1000);
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  return h ? `${h}h${String(m).padStart(2, '0')}m` : m ? `${m}m${String(s % 60).padStart(2, '0')}s` : `${s}s`;
}

// Who it is, for the log only. The Grafana dashboard games-online reads the join and leave lines: keep their format.
// The platform is the last word of the line.
// "probe" marks test clients (uid u1, u2..., headless browsers), which the dashboard skips.
function describe(req, uid, name) {
  const cc = req.headers['x-country-code'];
  const probe = /^u\d+$/.test(uid) || /HeadlessChrome| Claude\//.test(req.headers['user-agent'] || '');
  return `${/^[A-Z]{2}$/.test(cc) ? cc : '??'} uid ${uid.replace(/\s/g, '')} "${name}"${probe ? ' probe' : ''}`;
}

function elect(room, code) {
  const now = Date.now();
  let best = null;
  for (const c of room.clients.values()) {
    const fresh = now - c.seen < STALE_MS;
    if (!best || (fresh && !best.fresh) || (fresh === best.fresh && c.id < best.c.id)) best = { c, fresh };
  }
  if (!best || best.c.id === room.host) return;
  room.host = best.c.id;
  room.epoch += 1;
  console.log(`[${code}] host is ${room.host}, epoch ${room.epoch}`);
  sayAll(room, { t: 'host', id: room.host, epoch: room.epoch });
}

function refuse(ws, why) {
  ws.send(JSON.stringify({ t: 'no', why }));
  ws.close(1008, why);
}

wss.on('connection', (ws, req) => {
  const q = new URL(req.url || '/', 'http://relay').searchParams;
  const code = clean(q.get('room'), 8);
  const uid = clean(q.get('uid'), 40);
  const v = clean(q.get('v'), 16).replace(/\s/g, '');
  ws.on('error', () => {});
  if (!/^[0-9]{4,8}$/.test(code) || !uid) return refuse(ws, 'bad');
  let room = rooms.get(code);
  if (q.get('new') && room) return refuse(ws, 'taken');
  if (!room) {
    if (!q.get('new') && !q.get('re')) return refuse(ws, 'none');
    if (rooms.size >= MAX_ROOMS) return refuse(ws, 'full');
    room = { clients: new Map(), host: 0, epoch: Math.floor(Date.now() / 1000), family: family(v) };      // grows even if the room is made anew
    rooms.set(code, room);
  }
  if (room.family !== family(v)) return refuse(ws, 'version');
  for (const c of room.clients.values()) if (c.uid === uid) { c.replaced = true; drop(c); c.ws.close(4000, 'again'); }
  if (room.clients.size >= SEATS) return refuse(ws, 'full');

  const me = { id: nextId++, ws, uid, name: clean(q.get('name'), 16) || 'Player', seen: Date.now(), bytes: 0, since: Date.now(), joined: Date.now() };
  me.about = describe(req, uid, me.name);
  me.os = platform(clean(q.get('os'), 16), req.headers['user-agent'] || '');
  if (!rooms.has(code)) rooms.set(code, room);
  room.clients.set(me.id, me);
  if (!room.host) { room.host = me.id; room.epoch += 1; }
  console.log(`[${code}] +${me.id} v${v} ${me.about} (${room.clients.size} here, host ${room.host}) on ${me.os}`);
  say(me, { t: 'welcome', id: me.id, host: room.host, epoch: room.epoch, peers: [...room.clients.values()].filter((c) => c !== me).map((c) => ({ id: c.id, uid: c.uid, name: c.name })) });
  sayAll(room, { t: 'join', id: me.id, uid, name: me.name }, me);

  function drop(c) {
    if (!room.clients.delete(c.id)) return;
    console.log(`[${code}] -${c.id} after ${duration(Date.now() - c.joined)} ${c.about} (${room.clients.size} here) on ${c.os}`);
    sayAll(room, { t: 'leave', id: c.id, uid: c.uid });
    if (room.clients.size === 0) { rooms.delete(code); room.host = 0; }
    else if (room.host === c.id) { room.host = 0; elect(room, code); }
  }

  ws.on('message', (data, binary) => {
    const now = Date.now();
    me.seen = now;
    if (!binary || data.length < 5 || !room.clients.has(me.id)) return;
    if (now - me.since > 10000) { me.since = now; me.bytes = 0; }
    me.bytes += data.length;
    if (me.bytes > BYTES_PER_10S) return ws.close(1008, 'too much');
    const to = data.readInt32LE(0);
    data.writeInt32LE(me.id, 0);
    for (const c of room.clients.values()) {
      if (c !== me && (to === 0 || to === c.id) && c.ws.readyState === c.ws.OPEN) {
        if (!LAG) c.ws.send(data, { binary: true });
        else { c.at = Math.max(c.at || 0, now + LAG * (1 + Math.random())); setTimeout(() => c.ws.readyState === c.ws.OPEN && c.ws.send(data, { binary: true }), c.at - now); }
      }
    }
  });
  ws.on('close', () => drop(me));
});

setInterval(() => {
  const now = Date.now();
  for (const [code, room] of rooms) {
    for (const c of room.clients.values()) if (now - c.seen > DEAD_MS) c.ws.terminate();
    const h = room.clients.get(room.host);
    if (!h || now - h.seen > STALE_MS) elect(room, code);
  }
}, 500);

console.log(`MaxCraft relay on ${HOST}:${PORT}`);
