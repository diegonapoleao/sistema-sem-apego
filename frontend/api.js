window.API_BASE_URL = window.API_BASE_URL || 'http://127.0.0.1:8000/api';

window.apiRequest = async function (path, options = {}) {
  const headers = { 'Content-Type': 'application/json', ...(options.headers || {}) };
  const token = sessionStorage.getItem('ritmo-token');
  if (token) headers.Authorization = `Bearer ${token}`;
  const response = await fetch(`${window.API_BASE_URL}${path}`, { ...options, headers });
  if (response.status === 204) return null;
  const payload = await response.json().catch(() => ({}));
  if (!response.ok) {
    if (response.status === 401 && !location.pathname.endsWith('login.html')) {
      sessionStorage.removeItem('ritmo-token');
      location.replace('login.html');
    }
    throw new Error(payload.detail || 'Não foi possível concluir a solicitação.');
  }
  return payload;
};
