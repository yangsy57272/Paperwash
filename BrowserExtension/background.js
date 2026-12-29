const HOST = 'local.paperwash.focus';
const RULE_ID = 7001;
let port = null;
let lastSignature = '';
let chain = Promise.resolve();

function rulesFor(policy) {
  const domains = Array.isArray(policy.domains) ? policy.domains.filter(x => typeof x === 'string' && x.length > 0) : [];
  if (!policy.active || !domains.length || ![1, 2].includes(policy.mode)) return [];
  const condition = { urlFilter: '|http', resourceTypes: ['main_frame'] };
  if (policy.mode === 1) condition.requestDomains = domains;
  else condition.excludedRequestDomains = domains;
  return [{ id: RULE_ID, priority: 1, action: { type: 'redirect', redirect: { extensionPath: '/blocked.html' } }, condition }];
}

function synchronize(policy, connected) {
  chain = chain.catch(() => {}).then(async () => {
    const rules = rulesFor(policy);
    const signature = JSON.stringify(rules);
    if (signature !== lastSignature) {
      await chrome.declarativeNetRequest.updateSessionRules({ removeRuleIds: [RULE_ID], addRules: rules });
      lastSignature = signature;
    }
    await chrome.storage.local.set({ connected, workspace: policy.workspace || '', active: !!rules.length, mode: policy.mode || 0, count: (policy.domains || []).length, domains: Array.isArray(policy.domains) ? policy.domains : [], error: "" });
    await chrome.action.setBadgeText({ text: rules.length ? 'ON' : '' });
    await chrome.action.setBadgeBackgroundColor({ color: '#202020' });
  }).catch(async error => {
    await chrome.storage.local.set({ connected, active: false, error: String(error) });
  });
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
connect();
