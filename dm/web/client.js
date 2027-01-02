export const mode = '本地服务';
export const api = {
  async state() {
    const response = await fetch('/api/state');
    if (!response.ok) throw new Error('读取状态失败');
    return response.json();
  },
  async act(text) {
    const response = await fetch('/api/act', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ text }) });
    const data = await response.json();
    if (!response.ok) throw new Error(data.error);
    return data;
  },
};
