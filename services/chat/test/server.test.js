import assert from 'node:assert/strict';
import { once } from 'node:events';
import { afterEach, beforeEach, describe, it } from 'node:test';
import { io } from 'socket.io-client';
import { createServer } from '../src/server.js';

const FILM = '699b1f0e8c4a2d0012ab34cd';
const WORK = '699b1f0e8c4a2d0012ab34ce';
const MEMBERS = { [FILM]: ['alice', 'bob'], [WORK]: ['alice', 'carol'] };

function fakePresence() {
  let online = [];
  const typing = new Set();
  return {
    setOnlineUsers: async (usernames) => {
      online = [...new Set(usernames)].toSorted();
      return online;
    },
    setTyping: async (username, isTyping) => {
      if (isTyping) typing.add(username);
      else typing.delete(username);
    },
    getTypingUsers: async () => [...typing].filter((username) => online.includes(username)),
  };
}

describe('chat server', () => {
  let app;
  let presence;
  let revoked;
  let isMember;
  let clients;

  beforeEach(async () => {
    presence = fakePresence();
    revoked = new Set();
    isMember = async (discussion, username) => MEMBERS[discussion].includes(username);
    app = createServer({
      presence,
      isMember: (...args) => isMember(...args),
      isSessionActive: async (token) => !revoked.has(token),
      logger: false,
    });
    await app.listen({ port: 0, host: '127.0.0.1' });
    clients = [];
  });

  afterEach(async () => {
    for (const client of clients) client.disconnect();
    await app.close();
  });

  function connect({ username, token = `${username}-token`, auth = { discussion: FILM } }) {
    const client = io(`http://127.0.0.1:${app.server.address().port}`, {
      transports: ['websocket'],
      reconnection: false,
      forceNew: true,
      auth,
      extraHeaders: username ? { 'X-Authenticated-User': username, 'X-Session-Token': token } : {},
    });
    clients.push(client);
    return client;
  }

  async function join(username, options) {
    const client = connect({ username, ...options });
    const [update] = await once(client, 'presence');
    return { client, online: update.online };
  }

  it('takes the identity from the gateway, not from the client', async () => {
    const client = connect({ username: 'alice', auth: { discussion: FILM, username: 'admin' } });
    const [welcome] = await once(client, 'welcome');
    assert.equal(welcome.username, 'alice');
  });

  it('rejects a connection the gateway did not authenticate', async () => {
    const client = connect({ auth: { username: 'admin' } });
    const [error] = await once(client, 'connect_error');
    assert.equal(error.message, 'Authentication required');
  });

  for (const [name, discussion] of [
    ['a discussion of others', WORK],
    ['a malformed discussion', '../user'],
    ['no discussion', undefined],
    ['a discussion in an array', [FILM]],
  ]) {
    it(`rejects ${name}`, async () => {
      const client = connect({ username: 'bob', auth: { discussion } });
      const [error] = await once(client, 'connect_error');
      assert.equal(error.message, 'Discussion not found');
    });
  }

  it('keeps messages and typing within the discussion', async () => {
    const { client: alice } = await join('alice');
    const { client: bob } = await join('bob');
    const { client: carol } = await join('carol', { auth: { discussion: WORK } });
    const leaked = [];
    carol.on('message', (message) => leaked.push(message));
    carol.on('typing', (typing) => leaked.push(typing));

    alice.emit('typing', { isTyping: true });
    await once(bob, 'typing');
    alice.emit('message', { text: 'hello' });
    await once(bob, 'message');
    await new Promise((resolve) => setTimeout(resolve, 50));
    assert.deepEqual(leaked, []);
  });

  it('closes the sockets of a revoked session only', async () => {
    const { client: phone } = await join('alice', { token: 'phone' });
    const { client: laptop } = await join('alice', { token: 'laptop' });
    const disconnected = once(phone, 'disconnect');
    app.closeSession('phone');
    assert.deepEqual((await disconnected)[0], 'io server disconnect');
    assert.ok(laptop.connected);
  });

  it('closes a socket whose session is revoked while it connects', async () => {
    isMember = async () => {
      revoked.add('phone');
      app.closeSession('phone');
      return true;
    };
    const phone = connect({ username: 'alice', token: 'phone' });
    const [reason] = await once(phone, 'disconnect', { signal: AbortSignal.timeout(1000) });
    assert.equal(reason, 'io server disconnect');
  });

  it('closes a socket whose session expires', async (t) => {
    t.mock.timers.enable({ apis: ['setInterval'] });
    const { client: phone } = await join('alice', { token: 'phone' });
    const disconnected = once(phone, 'disconnect', { signal: AbortSignal.timeout(1000) });
    revoked.add('phone');
    t.mock.timers.tick(60_000);
    assert.equal((await disconnected)[0], 'io server disconnect');
  });

  it('broadcasts only the text of a message', async () => {
    const { client: alice } = await join('alice');
    const { client: bob } = await join('bob');
    alice.emit('message', { text: 'hello', from: 'admin' });
    const [message] = await once(bob, 'message');
    assert.equal(message.from, 'alice');
    assert.deepEqual(message.data, { text: 'hello' });
  });

  it('survives a malformed message', async () => {
    const { client: alice } = await join('alice');
    const { client: bob } = await join('bob');
    for (const data of [null, 'hello', { text: 42 }, { text: '' }, { text: 'a'.repeat(4097) }])
      alice.emit('message', data);
    alice.emit('message', { text: 'still here' });
    const [message] = await once(bob, 'message');
    assert.equal(message.data.text, 'still here');
  });

  it('tells the others who types and who leaves', async () => {
    const { client: alice } = await join('alice');
    const { client: bob, online } = await join('bob');
    assert.deepEqual(online, ['alice', 'bob']);

    alice.emit('typing', { isTyping: true });
    assert.deepEqual(await once(bob, 'typing'), [{ users: ['alice'] }]);

    alice.disconnect();
    assert.deepEqual(await once(bob, 'presence'), [{ online: ['bob'] }]);
  });

  it('keeps a user online until their last socket closes', async () => {
    const { client: bob } = await join('bob');
    const { client: phone } = await join('alice', { token: 'phone' });
    const { client: laptop } = await join('alice', { token: 'laptop' });
    await new Promise((resolve) => setTimeout(resolve, 50));
    phone.disconnect();
    assert.deepEqual(await once(bob, 'presence'), [{ online: ['alice', 'bob'] }]);
    laptop.disconnect();
    assert.deepEqual(await once(bob, 'presence'), [{ online: ['bob'] }]);
  });

  it('repeats who is online, for a presence that lost it', async (t) => {
    t.mock.timers.enable({ apis: ['setInterval'] });
    const server = createServer({ presence, isMember, logger: false });
    t.after(() => server.close());
    const reported = t.mock.method(presence, 'setOnlineUsers');
    t.mock.timers.tick(30_000);
    assert.deepEqual(reported.mock.calls[0].arguments, [[]]);
  });
});
