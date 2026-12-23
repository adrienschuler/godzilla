import { readFileSync } from 'node:fs';

/** Read the auth cookie out of an HTTPie session file. */
export function loadCookie(path) {
  const { cookies = [] } = JSON.parse(readFileSync(path, 'utf8'));
  const cookie = cookies.find(({ name }) => name === 'auth_token');
  if (!cookie) throw new Error(`no auth_token cookie in ${path}`);
  return `auth_token=${cookie.value}`;
}
