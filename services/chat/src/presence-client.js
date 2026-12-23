import { fileURLToPath } from 'node:url';
import { credentials, loadPackageDefinition } from '@grpc/grpc-js';
import { loadSync } from '@grpc/proto-loader';

const PROTO = fileURLToPath(new URL('../../../proto/presence.proto', import.meta.url));
const TIMEOUT_MS = 2000;

const { PresenceService } = loadPackageDefinition(loadSync(PROTO, { arrays: true })).presence;

export function createPresenceClient(host) {
  const client = new PresenceService(host, credentials.createInsecure());

  /** Resolves to the usernames in the response, if it has any. */
  const call = (method, request = {}) =>
    new Promise((resolve, reject) => {
      client[method](request, { deadline: Date.now() + TIMEOUT_MS }, (err, response) => {
        if (err) reject(err);
        else resolve(response.usernames);
      });
    });

  return {
    userConnected: (username) => call('userConnected', { username }),
    userDisconnected: (username) => call('userDisconnected', { username }),
    setTyping: (username, isTyping) => call('setTyping', { username, isTyping }),
    getOnlineUsers: () => call('getOnlineUsers'),
    getTypingUsers: () => call('getTypingUsers'),
  };
}
