import fastify from 'fastify';
import { createClient } from 'redis';
import { Server } from 'socket.io';
import { createHistoryClient } from './history-client.js';
import { createPresenceClient } from './presence-client.js';

const DISCUSSION_ID = /^[0-9a-f]{24}$/;
const PRESENCE_REPORT_MS = 30_000;
const SESSION_CHECK_MS = 60_000;
/** The limit of history, which counts code points. */
const TEXT_LENGTH = 4096;

export function createServer({ presence, isMember, isSessionActive, logger = true }) {
  const app = fastify({ logger });
  const io = new Server(app.server, {
    transports: ['websocket'],
    serveClient: false,
    maxHttpBufferSize: 16 * 1024,
    pingInterval: 10_000,
    pingTimeout: 5000,
  });

  /** Chat outlives presence: its failures are logged, not propagated. */
  async function track(update) {
    try {
      await update();
    } catch (err) {
      app.log.warn({ err }, 'presence update failed');
    }
  }

  /** The whole list each time: presence recovers from a crash on either side. */
  const reportOnline = () =>
    track(async () => {
      const usernames = [...io.sockets.sockets.values()].map((socket) => socket.data.username);
      io.emit('presence', { online: await presence.setOnlineUsers(usernames) });
    });
  setInterval(reportOnline, PRESENCE_REPORT_MS).unref();

  /** Presence knows who types, not in which discussion. */
  async function typingIn(discussion) {
    const sockets = await io.in(discussion).fetchSockets();
    const present = new Set(sockets.map((socket) => socket.data.username));
    return (await presence.getTypingUsers()).filter((username) => present.has(username));
  }

  /** Catches what `closeSession` cannot: expiry, and a logout before the socket joined its room. */
  async function closeIfRevoked(socket) {
    try {
      if (await isSessionActive(socket.data.token)) return;
    } catch (err) {
      app.log.error({ err }, 'session check failed');
    }
    socket.disconnect(true);
  }

  app.decorate('closeSession', (token) => io.in(`session:${token}`).disconnectSockets(true));
  app.get('/health', async () => ({ status: 'ok' }));
  app.addHook('preClose', async () => io.disconnectSockets(true));

  // The gateway sets both headers, and is the only pod the network policies let in.
  io.use(async (socket, next) => {
    const { 'x-authenticated-user': username, 'x-session-token': token } = socket.handshake.headers;
    const { discussion } = socket.handshake.auth;
    if (!username || !token) return next(new Error('Authentication required'));
    try {
      if (
        typeof discussion !== 'string' ||
        !DISCUSSION_ID.test(discussion) ||
        !(await isMember(discussion, username))
      ) {
        return next(new Error('Discussion not found'));
      }
    } catch (err) {
      app.log.error({ err }, 'membership check failed');
      return next(new Error('Service unavailable'));
    }
    socket.data = { username, token, discussion };
    next();
  });

  io.on('connection', (socket) => {
    const { username, token, discussion } = socket.data;
    socket.join([discussion, `session:${token}`]);
    closeIfRevoked(socket);
    const sessionCheck = setInterval(closeIfRevoked, SESSION_CHECK_MS, socket);
    app.log.info({ username }, 'user connected');
    socket.emit('welcome', { username });

    reportOnline();

    socket.on('message', (data) => {
      if (!data?.text || typeof data.text !== 'string' || [...data.text].length > TEXT_LENGTH)
        return;
      socket.to(discussion).emit('message', {
        from: username,
        data: { text: data.text },
        timestamp: new Date().toISOString(),
      });
    });

    socket.on('typing', (data) =>
      track(async () => {
        await presence.setTyping(username, Boolean(data?.isTyping));
        socket.to(discussion).emit('typing', { users: await typingIn(discussion) });
      }),
    );

    socket.on('disconnect', async () => {
      clearInterval(sessionCheck);
      app.log.info({ username }, 'user disconnected');
      await reportOnline();
      await track(async () => {
        io.to(discussion).emit('typing', { users: await typingIn(discussion) });
      });
    });
  });

  return app;
}

if (import.meta.main) {
  const {
    PORT = 3000,
    PRESENCE_HOST = 'localhost:50051',
    HISTORY_URL = 'http://localhost:8000',
    REDIS_URL = 'redis://localhost:6379',
  } = process.env;
  const redis = createClient({ url: REDIS_URL });
  const app = createServer({
    presence: createPresenceClient(PRESENCE_HOST),
    isMember: createHistoryClient(HISTORY_URL).isMember,
    isSessionActive: async (token) => (await redis.exists(`session:${token}`)) === 1,
  });
  const subscriber = redis.duplicate();
  for (const client of [redis, subscriber]) {
    client.on('error', (err) => app.log.error({ err }, 'redis failed'));
    app.addHook('onClose', async () => client.destroy());
  }
  process.once('SIGTERM', () => app.close());

  await Promise.all([redis.connect(), subscriber.connect()]);
  await subscriber.subscribe('session:revoked', app.closeSession);
  await app.listen({ port: Number(PORT), host: '0.0.0.0' });
}
