async function render() {
  const state = await chrome.storage.local.get(['connected','workspace','active','mode','count','error','blocked','workspaceActive','theme']);
  document.documentElement.dataset.theme = state.theme || 'system';
  document.querySelector('#badge').textContent = state.connected ? (state.active ? 'Focus active' : 'Connected') : 'Not connected';
  document.querySelector('#workspace').textContent = state.workspace || 'No active workspace';
  document.querySelector('#detail').textContent = state.active ? `${Object.keys(state.blocked || {}).length} website limits active. ${state.workspaceActive ? 'Workspace rules are active.' : ''}` : 'Website rules are idle. Configure them in Paperwash.';
}
document.querySelector('#reconnect').addEventListener('click', () => { chrome.runtime.sendMessage({type:'reconnect'}); setTimeout(render,500); });
chrome.storage.onChanged.addListener(render);render();
