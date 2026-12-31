// Only the current hostname is inspected. Existing pages stay loaded behind the gate.
let gate = null;
let lastFocus = null;
function matches(hostname, domains) {
  return Array.isArray(domains) && domains.some(d => hostname === d || hostname.endsWith('.' + d));
}
function restriction(state, hostname) {
  if (matches(hostname, state.grace)) return null;
  for (const [domain, rule] of Object.entries(state.blocked || {})) {
    if (matches(hostname, [domain])) return rule;
  }
  if (!(state.workspaceActive ?? state.active) || !state.domains?.length) return null;
  const listed = matches(hostname, state.domains);
  if (state.mode === 1 ? listed : state.mode === 2 && !listed) return { reason: 'Workspace restriction' };
  return null;
}
function shouldGate(state, hostname) { return !!restriction(state, hostname); }
function blockInput(event) {
  if (!gate) return;
  // Browser-level shortcuts, such as switching tabs, remain available.
  if (event.type === 'keydown' && (event.metaKey || event.ctrlKey)) return;
  event.preventDefault();event.stopImmediatePropagation();
}
let gateDetail = null;
function setGate(rule) {
  const active = !!rule;
  if (active && !gate) {
    if (!document.documentElement) { addEventListener('DOMContentLoaded', () => refresh(), {once:true}); return; }
    lastFocus = document.activeElement;
    gate = document.createElement('div');gate.id = 'paperwash-focus-gate';
    gate.style.cssText = 'all:initial;position:fixed;inset:0;z-index:2147483647;background:#202020;display:grid;place-items:center;';
    const shadow = gate.attachShadow({mode:'closed'});
    const sheet = document.createElement('section');sheet.style.cssText = 'max-width:480px;margin:24px;padding:48px;background:#fdfdfd;border:1px solid #ddd;border-radius:24px;color:#151515;font-family:-apple-system,BlinkMacSystemFont,Arial,sans-serif;';
    const caption = document.createElement('div');caption.textContent = 'PAPERWASH · FOCUS';caption.style.cssText = 'font-size:12px;letter-spacing:2px;color:#666;';
    const heading = document.createElement('h1');heading.textContent = 'Back to what matters.';heading.style.cssText = 'font:400 44px/1.1 Baskerville,Georgia,serif;margin:19px 0;';
    const body = document.createElement('p');gateDetail = body;body.style.cssText = 'font:15px/1.6 -apple-system,Arial,sans-serif;color:#666;';
    sheet.append(caption,heading,body);shadow.append(sheet);gate.tabIndex = -1;document.documentElement.append(gate);gate.focus({preventScroll:true});
    for (const type of ['keydown','keyup','pointerdown','click','wheel','touchstart']) document.addEventListener(type,blockInput,{capture:true,passive:false});
  } else if (!active && gate) {
    gate.remove();gate = null;gateDetail = null;
    for (const type of ['keydown','keyup','pointerdown','click','wheel','touchstart']) document.removeEventListener(type,blockInput,true);
    if(lastFocus && typeof lastFocus.focus === 'function') lastFocus.focus({preventScroll:true});lastFocus = null;
  }
  if (gateDetail && rule) {
    const until = rule.until ? ' Available at ' + new Date(rule.until * 1000).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) + '.' : '';
    gateDetail.textContent = (rule.reason || 'This website is restricted') + '.' + until + ' Switch tabs or manage your allowance in Paperwash.';
  }
}
async function refresh() {
  const state = await chrome.storage.local.get(['active','workspaceActive','mode','domains','blocked','grace']);setGate(restriction(state, location.hostname.toLowerCase()));
}
chrome.storage.onChanged.addListener(refresh);refresh();
