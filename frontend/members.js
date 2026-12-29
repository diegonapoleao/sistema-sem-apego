const pendingList = document.querySelector('#pending-list');
const memberList = document.querySelector('#member-list');
const message = document.querySelector('#members-message');
const dialog = document.querySelector('#member-dialog');
const form = document.querySelector('#member-form');

function textElement(tag, text, className = '') { const node = document.createElement(tag); node.textContent = text || ''; node.className = className; return node; }

async function loadMembers() {
  try {
    const user = await apiRequest('/auth/me');
    if (user.role !== 'producer') throw new Error('Apenas o produtor pode aprovar e gerenciar integrantes.');
    const [pending, members] = await Promise.all([apiRequest('/admin/pending'), apiRequest('/members')]);
    pendingList.replaceChildren();
    if (!pending.length) pendingList.append(textElement('p', 'Nenhum cadastro pendente.', 'text-sm text-slate-500'));
    pending.forEach((person) => {
      const card = document.createElement('article'); card.className = 'flex flex-col gap-3 rounded-xl border bg-white p-4 sm:flex-row sm:items-center sm:justify-between';
      const info = document.createElement('div'); info.append(textElement('strong', person.full_name), textElement('p', `${person.username} · ${person.phone}${person.instrument ? ` · ${person.instrument}` : ''}`, 'text-sm text-slate-600'));
      const actions = document.createElement('div'); actions.className = 'flex gap-2';
      const role = document.createElement('select'); role.className = 'rounded-lg border-slate-300 text-sm'; role.innerHTML = '<option value="musician">Músico</option><option value="artist">Artista</option>';
      const approve = textElement('button', 'Aprovar', 'rounded-lg bg-green-700 px-3 py-2 text-sm font-semibold text-white'); approve.type = 'button';
      approve.addEventListener('click', async () => { try { await apiRequest(`/admin/users/${person.id}/approve`, { method: 'PATCH', body: JSON.stringify({ role: role.value }) }); await loadMembers(); } catch (error) { message.textContent = error.message; } });
      const reject = textElement('button', 'Recusar', 'rounded-lg border px-3 py-2 text-sm font-semibold text-red-700'); reject.type = 'button';
      reject.addEventListener('click', async () => { if (!confirm(`Recusar o cadastro de ${person.full_name}?`)) return; try { await apiRequest(`/admin/users/${person.id}/reject`, { method: 'PATCH' }); await loadMembers(); } catch (error) { message.textContent = error.message; } });
      actions.append(role, approve, reject); card.append(info, actions); pendingList.append(card);
    });
    memberList.replaceChildren();
    if (!members.length) memberList.append(textElement('p', 'Nenhum integrante aprovado.', 'text-sm text-slate-500'));
    members.forEach((person) => {
      const card = document.createElement('article'); card.className = 'rounded-xl border bg-white p-4';
      card.append(textElement('strong', person.full_name), textElement('p', `${person.role === 'artist' ? 'Artista' : 'Músico'} · ${person.instrument || 'Função não informada'}`, 'text-sm text-slate-600'), textElement('p', person.phone, 'text-sm text-slate-600'));
      const actions = document.createElement('div'); actions.className = 'mt-3 flex gap-2';
      const edit = textElement('button', 'Editar', 'rounded-lg bg-slate-100 px-3 py-2 text-sm font-semibold'); edit.type = 'button'; edit.addEventListener('click', () => { form.elements.id.value = person.member_id; form.elements.full_name.value = person.full_name; form.elements.phone.value = person.phone; form.elements.instrument.value = person.instrument || ''; form.elements.role.value = person.role; dialog.showModal(); });
      const remove = textElement('button', 'Desativar', 'rounded-lg px-3 py-2 text-sm font-semibold text-red-700'); remove.type = 'button'; remove.addEventListener('click', async () => { if (!confirm(`Desativar ${person.full_name}?`)) return; try { await apiRequest(`/admin/members/${person.member_id}`, { method: 'DELETE' }); await loadMembers(); } catch (error) { message.textContent = error.message; } });
      actions.append(edit, remove); card.append(actions); memberList.append(card);
    });
  } catch (error) { message.textContent = error.message; }
}

document.querySelector('#cancel-member').addEventListener('click', () => dialog.close());
form.addEventListener('submit', async (event) => { event.preventDefault(); const data = Object.fromEntries(new FormData(form)); const id = data.id; delete data.id; try { await apiRequest(`/admin/members/${id}`, { method: 'PATCH', body: JSON.stringify(data) }); dialog.close(); await loadMembers(); } catch (error) { message.textContent = error.message; } });
loadMembers();
