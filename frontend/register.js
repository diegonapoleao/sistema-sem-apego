const registerForm = document.querySelector('#register-form');
registerForm.addEventListener('submit', async (event) => {
  event.preventDefault();
  const message = document.querySelector('#register-message');
  const data = Object.fromEntries(new FormData(registerForm));
  message.classList.remove('hidden', 'bg-red-50', 'text-red-700');
  message.classList.add('bg-amber-50', 'text-amber-900');
  message.textContent = 'Enviando cadastro…';
  try {
    await apiRequest('/auth/register', { method: 'POST', body: JSON.stringify(data) });
    registerForm.reset();
    message.textContent = 'Cadastro enviado. Aguarde a aprovação do produtor para entrar.';
  } catch (error) {
    message.classList.remove('bg-amber-50', 'text-amber-900');
    message.classList.add('bg-red-50', 'text-red-700');
    message.textContent = error.message;
  }
});
