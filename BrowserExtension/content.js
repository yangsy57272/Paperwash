// Only the current hostname is inspected. Existing pages stay loaded behind the gate.
let gate = null;
let lastFocus = null;
function shouldGate(state, hostname) {
  if (!state.active || !Array.isArray(state.domains) || !state.domains.length) return false;
  const listed = state.domains.some(d => hostname === d || hostname.endsWith('.' + d));
  return state.mode === 1 ? listed : state.mode === 2 && !listed;
}
function blockInput(event) {
  if (!gate) return;
  // Browser-level shortcuts, such as switching tabs, remain available.
  if (event.type === 'keydown' && (event.metaKey || event.ctrlKey)) return;
  event.preventDefault();event.stopImmediatePropagation();
}
function setGate(active) {
  if (active && !gate) {
    if (!document.documentElement) { addEventListener('DOMContentLoaded', () => refresh(), {once:true}); return; }
    lastFocus = document.activeElement;
    gate = document.createElement('div');gate.id = 'paperwash-focus-gate';
    gate.style.cssText = 'all:initial;position:fixed;inset:0;z-index:2147483647;background:#fafafa;display:grid;place-items:center;';
    const shadow = gate.attachShadow({mode:'closed'});
    const sheet = document.createElement('section');sheet.style.cssText = 'max-width:480px;margin:24px;padding:48px;background:#fff;border:1px solid #ddd;border-radius:24px;color:#151515;font-family:-apple-system,BlinkMacSystemFont,Arial,sans-serif;';
    const caption = document.createElement('div');caption.textContent = 'PAPERWASH · FOCUS';caption.style.cssText = 'font-size:12px;letter-spacing:2px;color:#666;';
    const heading = document.createElement('h1');heading.textContent = 'Back to what matters.';heading.style.cssText = 'font:400 44px/1.1 Georgia,serif;margin:19px 0;';
    const body = document.createElement('p');body.textContent = 'This tab is outside your workspace rules. Your page will be here when focus ends.';body.style.cssText = 'font:15px/1.6 -apple-system,Arial,sans-serif;color:#666;';
    sheet.append(caption,heading,body);shadow.append(sheet);gate.tabIndex = -1;document.documentElement.append(gate);gate.focus({preventScroll:true});
    for (const type of ['keydown','keyup','pointerdown','click','wheel','touchstart']) document.addEventListener(type,blockInput,{capture:true,passive:false});
  } else if (!active && gate) {
    gate.remove();gate = null;
    for (const type of ['keydown','keyup','pointerdown','click','wheel','touchstart']) document.removeEventListener(type,blockInput,true);
    if(lastFocus && typeof lastFocus.focus === 'function') lastFocus.focus({preventScroll:true});lastFocus = null;
  }
}
async function refresh() {
  const state = await chrome.storage.local.get(['active','mode','domains']);setGate(shouldGate(state, location.hostname.toLowerCase()));
}
chrome.storage.onChanged.addListener(refresh);refresh();
