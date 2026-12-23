const TIMEOUT_MS = 2000;

export function createHistoryClient(url) {
  return {
    /** History answers 404 for a discussion the user does not belong to. */
    async isMember(discussion, username) {
      const res = await fetch(`${url}/discussion/${discussion}/messages?limit=1`, {
        headers: { 'X-Authenticated-User': username },
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
      await res.body?.cancel();
      if (!res.ok && res.status !== 404) throw new Error(`history answered ${res.status}`);
      return res.ok;
    },
  };
}
