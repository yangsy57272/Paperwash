async function render() {
  const state = await chrome.storage.local.get(['connected','workspace','active','mode','count','error']);
  document.querySelector('#badge').textContent = state.connected ? (state.active ? 'Focus active' : 'Connected') : 'Not connected';
  document.querySelector('#workspace').textContent = state.workspace || 'No active workspace';
  document.querySelector('#detail').textContent = state.active ? `${state.mode === 2 ? 'Allowing' : 'Blocking'} ${state.count} domain${state.count === 1 ? '' : 's'}.` : 'Website rules are idle. Configure them in Paperwash.';
}
document.querySelector('#reconnect').addEventListener('click', () => { chrome.runtime.sendMessage({type:'reconnect'}); setTimeout(render,500); });
chrome.storage.onChanged.addListener(render);render();
