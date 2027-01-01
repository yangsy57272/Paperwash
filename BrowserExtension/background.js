const HOST = 'local.paperwash.focus';
const RULE_IDS = [7001, 7002];
let port = null;
let lastSignature = '';
let chain = Promise.resolve();

function rulesFor(policy) {
  const domains = Array.isArray(policy.domains) ? policy.domains.filter(x => typeof x === 'string' && x.length > 0) : [];
  const grace = Array.isArray(policy.grace) ? policy.grace : [];
  const rules = [];
  const redirect = { type: 'redirect', redirect: { regexSubstitution: chrome.runtime.getURL('blocked.html') + '#\\1' } };
  if (policy.active && domains.length && [1, 2].includes(policy.mode)) {
    const condition = { regexFilter: '^(https?://.*)$', resourceTypes: ['main_frame'] };
    if (policy.mode === 1) {
      condition.requestDomains = domains;
      if (grace.length) condition.excludedRequestDomains = grace;
    } else condition.excludedRequestDomains = [...new Set([...domains, ...grace])];
    rules.push({ id: RULE_IDS[0], priority: 1, action: redirect, condition });
  }
  const blocked = Object.keys(policy.blocked || {});
  if (blocked.length) {
    const condition = { regexFilter: '^(https?://.*)$', resourceTypes: ['main_frame'], requestDomains: blocked };
    if (grace.length) condition.excludedRequestDomains = grace;
    rules.push({ id: RULE_IDS[1], priority: 2, action: redirect, condition });
  }
  return rules;
}

function synchronize(policy, connected) {
  chain = chain.catch(() => {}).then(async () => {
    const rules = rulesFor(policy);
    const signature = JSON.stringify(rules);
    if (signature !== lastSignature) {
      await chrome.declarativeNetRequest.updateSessionRules({ removeRuleIds: RULE_IDS, addRules: rules });
      lastSignature = signature;
    }
    await chrome.storage.local.set({
      connected, workspace: policy.workspace || '', active: !!rules.length,
      workspaceActive: !!policy.active, mode: policy.mode || 0,
      count: (policy.domains || []).length, domains: policy.domains || [],
      blocked: policy.blocked || {}, grace: policy.grace || [], error: '',
      theme: ['light', 'dark'].includes(policy.theme) ? policy.theme : 'system'
    });
    await chrome.action.setBadgeText({ text: rules.length ? 'ON' : '' });
    await chrome.action.setBadgeBackgroundColor({ color: '#202020' });
  }).catch(async error => {
    await chrome.storage.local.set({ connected, active: false, error: String(error) });
  });
}

// Only the foreground hostname leaves the browser. Paths and titles are never sent.
async function sendActivity() {
  if (!port) return;
  try {
    const window = await chrome.windows.getLastFocused();
    const [tab] = await chrome.tabs.query({ active: true, windowId: window.id });
    let host = '';
    const url = new URL(tab?.url || 'about:blank');
    if (['http:', 'https:'].includes(url.protocol)) host = url.hostname;
    port?.postMessage({ type: 'active', host, focused: !!window.focused });
  } catch (_) {
    try { port?.postMessage({ type: 'active', host: '', focused: false }); } catch (_) {}
  }
}

function connect() {
  if (port) return;
  try {
    port = chrome.runtime.connectNative(HOST);
    port.onMessage.addListener(policy => synchronize(policy, true));
    port.onDisconnect.addListener(() => {
      void chrome.runtime.lastError;
      port = null;
      lastSignature = '';
      synchronize({}, false);
    });
    sendActivity();
  } catch (_) {
    port = null;
    synchronize({}, false);
  }
}
chrome.runtime.onInstalled.addListener(connect);
chrome.runtime.onStartup.addListener(connect);
chrome.alarms.onAlarm.addListener(alarm => { if (alarm.name === 'paperwash-reconnect') connect(); });
chrome.alarms.create('paperwash-reconnect', { periodInMinutes: 0.5 });
chrome.runtime.onMessage.addListener(message => { if (message.type === 'reconnect') connect(); });
chrome.tabs.onActivated.addListener(sendActivity);
chrome.tabs.onUpdated.addListener((_, change, tab) => { if (tab.active && change.url) sendActivity(); });
chrome.windows.onFocusChanged.addListener(sendActivity);
setInterval(sendActivity, 2000);
connect();
