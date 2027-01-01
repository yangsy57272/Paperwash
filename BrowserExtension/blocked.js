let original;
try {
  const candidate = new URL(location.hash.slice(1));
  if (['http:', 'https:'].includes(candidate.protocol)) original = candidate;
} catch (_) {}
const matches = (hostname, domains) => Array.isArray(domains) && domains.some(d => hostname === d || hostname.endsWith('.' + d));
async function refresh() {
  if (!original) return;
  const state = await chrome.storage.local.get(['active', 'workspaceActive', 'mode', 'domains', 'blocked', 'grace', 'theme']);
  document.documentElement.dataset.theme = state.theme || 'system';
  const host = original.hostname.toLowerCase();
  let restriction = null;
  if (!matches(host, state.grace)) {
    for (const [domain, rule] of Object.entries(state.blocked || {})) if (matches(host, [domain])) { restriction = rule; break; }
    const listed = matches(host, state.domains);
    if (!restriction && state.workspaceActive && state.domains?.length && (state.mode === 1 ? listed : state.mode === 2 && !listed)) restriction = { reason: 'Workspace website rule' };
  }
  if (!restriction) { location.replace(original.href); return; }
  document.querySelector('#heading').textContent = host;
  document.querySelector('#reason').textContent = restriction.reason || 'This website is restricted.';
  const seconds = Math.max(0, Math.ceil((restriction.until || 0) - Date.now() / 1000));
  document.querySelector('#timer').textContent = restriction.until ? 'Available in ' + Math.floor(seconds / 60) + 'm ' + seconds % 60 + 's.' : 'Available according to your Paperwash rules.';
}
document.querySelector('#back').addEventListener('click', () => { if (history.length > 1) history.back(); else location.replace('about:blank'); });
document.querySelector('#blank').addEventListener('click', () => location.replace('about:blank'));
chrome.storage.onChanged.addListener(refresh);
setInterval(refresh, 1000);
refresh();
