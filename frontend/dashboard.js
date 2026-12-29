const fmtDate = (value) => new Intl.DateTimeFormat('pt-BR', { dateStyle: 'medium' }).format(new Date(`${value}T12:00:00`));
const fmtTime = (value) => (value || '').slice(0, 5);
const eventLabel = (event) => event.event_type === 'show' ? 'Show' : 'Ensaio';
let currentUser;
let nextEvent;
let editingEventId = null;

function setMessage(text) { window.alert(text); }

function setAttendanceStatus(status) {
  const badge = document.querySelector('#my-rsvp-badge');
  if (!badge) return;
  badge.textContent = status === 'going' ? 'Sua presença: Confirmada' : status === 'unavailable' ? 'Sua presença: Não poderei ir' : 'Sua presença: Pendente';
}

function updateCounts(counts) {
  const confirmed = counts.going || 0;
  const absent = counts.unavailable || 0;
  const pending = counts.pending || 0;
  const setText = (id, value) => { const element = document.getElementById(id); if (element) element.textContent = value; };
  setText('summary-confirmed-count', String(confirmed));
  setText('count-confirmed', `${confirmed} integrantes`);
  setText('count-pending', `${pending} integrantes`);
  setText('count-absent', `${absent} integrantes`);
  const total = Math.max(confirmed + absent + pending, 1);
  [['bar-confirmed', confirmed], ['bar-pending', pending], ['bar-absent', absent]].forEach(([id, count]) => {
    const bar = document.getElementById(id);
    if (bar) bar.style.width = `${(count / total) * 100}%`;
  });
}

function makeEventCard(event) {
  const card = document.createElement('article');
  card.className = 'bg-light-surface-container-lowest rounded-lg border border-light-outline-variant p-gutter-lg shadow-sm flex flex-col justify-between gap-gutter-sm';
  const badge = document.createElement('span');
  badge.className = 'inline-flex items-center w-fit rounded-full bg-light-secondary-container text-light-on-secondary-container px-2.5 py-0.5 font-body text-label-sm';
  badge.textContent = eventLabel(event);
  const title = document.createElement('h3');
  title.className = 'font-body text-title-md text-light-primary';
  title.textContent = event.title;
  const dateLine = document.createElement('p');
  dateLine.className = 'font-body text-body-md text-light-on-surface-variant';
  dateLine.textContent = `${fmtDate(event.event_date)} · ${fmtTime(event.start_time)}${event.soundcheck_time ? ` · Passagem de som ${fmtTime(event.soundcheck_time)}` : ''}`;
  const place = document.createElement('p');
  place.className = 'font-body text-body-md text-light-on-surface-variant';
  place.textContent = event.location;
  card.append(badge, title, dateLine, place);
  if (currentUser.role === 'artist' || currentUser.role === 'producer') {
    const actions = document.createElement('div');
    actions.className = 'flex gap-2 pt-2';
    const edit = document.createElement('button');
    edit.type = 'button'; edit.className = 'rounded-md bg-light-surface-container-low px-3 py-2 text-sm font-semibold text-light-primary'; edit.textContent = 'Editar';
    edit.addEventListener('click', () => openEventEditor(event));
    const remove = document.createElement('button');
    remove.type = 'button'; remove.className = 'rounded-md px-3 py-2 text-sm font-semibold text-red-700'; remove.textContent = 'Excluir';
    remove.addEventListener('click', async () => {
      if (!window.confirm(`Excluir o evento “${event.title}”?`)) return;
      try { await apiRequest(`/events/${event.id}`, { method: 'DELETE' }); await loadDashboard(); }
      catch (error) { setMessage(error.message); }
    });
    actions.append(edit, remove); card.append(actions);
  }
  return card;
}

async function showAttendance(event) {
  try {
    const rows = await apiRequest(`/events/${event.id}/attendance`);
    const dialog = document.createElement('dialog');
    dialog.className = 'w-[min(92vw,620px)] rounded-xl border border-light-outline-variant bg-light-surface-container-lowest p-6 shadow-xl';
    const heading = document.createElement('h2'); heading.className = 'text-xl font-bold text-light-primary'; heading.textContent = `Presenças · ${event.title}`;
    const list = document.createElement('ul'); list.className = 'mt-4 max-h-[60vh] space-y-2 overflow-auto';
    rows.forEach((row) => {
      const item = document.createElement('li'); item.className = 'flex justify-between gap-3 rounded-md bg-light-surface-container-low p-3';
      const name = document.createElement('span'); name.textContent = `${row.full_name}${row.instrument ? ` · ${row.instrument}` : ''}`;
      const status = document.createElement('strong'); status.textContent = row.status === 'going' ? 'Vai' : row.status === 'unavailable' ? 'Não poderá' : 'Pendente';
      item.append(name, status); list.append(item);
    });
    const close = document.createElement('button'); close.type = 'button'; close.className = 'mt-4 rounded-md bg-light-primary px-4 py-2 text-white'; close.textContent = 'Fechar'; close.addEventListener('click', () => dialog.close());
    dialog.append(heading, list, close); document.body.append(dialog); dialog.addEventListener('close', () => dialog.remove()); dialog.showModal();
  } catch (error) { setMessage(error.message); }
}

async function loadDashboard() {
  const [dashboard, events] = await Promise.all([apiRequest('/dashboard'), apiRequest('/events')]);
  const memberCard = document.querySelector('#resumo-banda article span[data-design-text-token="display-lg"]');
  if (memberCard) memberCard.textContent = String(dashboard.member_count);
  const greeting = document.querySelector('main h1');
  if (greeting) greeting.textContent = `Olá, ${currentUser.full_name}`;
  const roleText = document.getElementById('greeting-role');
  if (roleText) roleText.textContent = currentUser.role === 'producer' ? 'Produtor da banda' : currentUser.role === 'artist' ? 'Artista' : 'Músico da banda';
  document.querySelectorAll('#btn-role-admin, #btn-role-musico, #btn-mobile-role').forEach((button) => button.hidden = true);
  const canManage = currentUser.role === 'producer' || currentUser.role === 'artist';
  const createButton = document.getElementById('btn-novo-evento');
  if (createButton) createButton.hidden = !canManage;
  nextEvent = dashboard.next_event;
  const eventCard = document.getElementById('evento-destaque');
  if (nextEvent && eventCard) {
    const title = eventCard.querySelector('h2'); if (title) title.textContent = nextEvent.title;
    const meta = eventCard.querySelectorAll('span[data-design-text-token="body-md"]');
    if (meta[0]) meta[0].textContent = `${fmtDate(nextEvent.event_date)} · Show ${fmtTime(nextEvent.start_time)}${nextEvent.soundcheck_time ? ` · Passagem de som ${fmtTime(nextEvent.soundcheck_time)}` : ''}`;
    if (meta[1]) meta[1].textContent = nextEvent.location;
    const heading = eventCard.querySelector('span[data-design-text-token="label-sm"]'); if (heading) heading.textContent = eventLabel(nextEvent).toUpperCase();
    setAttendanceStatus(dashboard.my_status || 'pending');
    const going = document.getElementById('btn-rsvp-vou');
    const unavailable = document.getElementById('btn-rsvp-nao');
    if (!currentUser.member_id) { if (going) going.hidden = true; if (unavailable) unavailable.hidden = true; }
    if (going) going.onclick = () => updateAttendance('going');
    if (unavailable) unavailable.onclick = () => updateAttendance('unavailable');
    const details = [...eventCard.querySelectorAll('a')].find((link) => link.textContent.includes('lista de presenças'));
    if (details && canManage) { details.href = '#'; details.addEventListener('click', (e) => { e.preventDefault(); showAttendance(nextEvent); }); }
  } else if (eventCard) {
    const title = eventCard.querySelector('h2'); if (title) title.textContent = 'Nenhum evento futuro cadastrado';
  }
  updateCounts(dashboard.confirmations);
  const localNow = new Date();
  const today = `${localNow.getFullYear()}-${String(localNow.getMonth() + 1).padStart(2, '0')}-${String(localNow.getDate()).padStart(2, '0')}`;
  const upcoming = events.filter((event) => event.event_date >= today);
  const grid = document.getElementById('event-list-grid');
  if (grid) { grid.replaceChildren(); upcoming.forEach((event) => grid.append(makeEventCard(event))); }
  const countCard = document.querySelectorAll('#resumo-banda article')[1]?.querySelector('span[data-design-text-token="body-md"]');
  if (countCard) countCard.textContent = `${upcoming.length} próximos eventos`;
}

async function updateAttendance(status) {
  if (!nextEvent) return;
  try { await apiRequest(`/events/${nextEvent.id}/attendance/me`, { method: 'PUT', body: JSON.stringify({ status }) }); setAttendanceStatus(status); await loadDashboard(); }
  catch (error) { setMessage(error.message); }
}

function openEventEditor(event = null) {
  const modal = document.getElementById('modal-novo-evento');
  const form = document.getElementById('form-novo-evento');
  editingEventId = event ? event.id : null;
  form.reset();
  document.getElementById('modal-titulo').textContent = event ? 'Editar evento da banda' : 'Novo evento da banda';
  if (event) {
    form.elements.title.value = event.title;
    form.elements.event_type.value = event.event_type;
    form.elements.event_date.value = event.event_date;
    form.elements.start_time.value = fmtTime(event.start_time);
    form.elements.soundcheck_time.value = fmtTime(event.soundcheck_time);
    form.elements.location.value = event.location;
    form.elements.notes.value = event.notes || '';
  }
  const isShow = form.elements.event_type.value === 'show';
  document.getElementById('soundcheck-field').hidden = !isShow;
  form.elements.soundcheck_time.required = isShow;
  modal.hidden = false;
}

async function initializeDashboard() {
  if (!sessionStorage.getItem('ritmo-token')) { location.replace('login.html'); return; }
  try {
    currentUser = await apiRequest('/auth/me');
    await loadDashboard();
    const modal = document.getElementById('modal-novo-evento');
    const closeModal = () => { modal.hidden = true; };
    document.getElementById('btn-novo-evento')?.addEventListener('click', () => openEventEditor());
    document.getElementById('btn-fechar-modal')?.addEventListener('click', closeModal);
    document.getElementById('btn-cancelar-modal')?.addEventListener('click', closeModal);
    const form = document.getElementById('form-novo-evento');
    form.elements.event_type.addEventListener('change', () => {
      const isShow = form.elements.event_type.value === 'show';
      document.getElementById('soundcheck-field').hidden = !isShow;
      form.elements.soundcheck_time.required = isShow;
    });
    form.addEventListener('submit', async (event) => {
      event.preventDefault();
      const data = Object.fromEntries(new FormData(form));
      data.soundcheck_time = data.event_type === 'show' ? data.soundcheck_time || null : null;
      data.notes = data.notes || null;
      try {
        await apiRequest(editingEventId ? `/events/${editingEventId}` : '/events', { method: editingEventId ? 'PATCH' : 'POST', body: JSON.stringify(data) });
        closeModal(); form.reset(); await loadDashboard();
      } catch (error) { setMessage(error.message); }
    });
    document.querySelectorAll('a').forEach((link) => {
      if (link.textContent.trim() === 'Sair') link.addEventListener('click', (e) => { e.preventDefault(); sessionStorage.removeItem('ritmo-token'); location.replace('login.html'); });
    });
  } catch (error) { setMessage(error.message); }
}

initializeDashboard();
