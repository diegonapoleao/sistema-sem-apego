const loginForm = document.querySelector('#login-form');
if (sessionStorage.getItem('ritmo-token')) location.replace('index.html');
loginForm.addEventListener('submit', async (event) => {
  event.preventDefault();
  const data = Object.fromEntries(new FormData(loginForm));
  const message = document.querySelector('#login-error');
  message.classList.add('hidden');
  try {
    const result = await apiRequest('/auth/login', { method: 'POST', body: JSON.stringify(data) });
    sessionStorage.setItem('ritmo-token', result.access_token);
    location.replace('index.html');
  } catch (error) {
    message.textContent = error.message;
    message.classList.remove('hidden');
  }
});
