import assert from 'node:assert/strict';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, before, describe, it } from 'node:test';
import { loadCookie } from '../src/session.js';

describe('loadCookie', () => {
  let dir;
  let file;

  before(() => {
    dir = mkdtempSync(join(tmpdir(), 'session-test-'));
    file = join(dir, 'session.json');
  });

  after(() => rmSync(dir, { recursive: true }));

  it('reads the auth cookie', () => {
    const cookies = [
      { name: 'theme', value: 'dark' },
      { name: 'auth_token', value: '9f86d081884c7d65' },
    ];
    writeFileSync(file, JSON.stringify({ cookies }));
    assert.equal(loadCookie(file), 'auth_token=9f86d081884c7d65');
  });

  for (const session of [{}, { cookies: [{ name: 'theme', value: 'dark' }] }]) {
    it(`rejects a session without one: ${JSON.stringify(session)}`, () => {
      writeFileSync(file, JSON.stringify(session));
      assert.throws(() => loadCookie(file), /no auth_token cookie/);
    });
  }
});
