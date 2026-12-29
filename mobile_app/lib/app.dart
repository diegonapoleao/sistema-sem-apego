import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const ink = Color(0xFF17243B);
const navy = Color(0xFF1C2C49);
const coral = Color(0xFFE8785C);
const canvas = Color(0xFFF7F6F2);
const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/api');

class RitmoDaBandaApp extends StatefulWidget {
  const RitmoDaBandaApp({super.key});
  @override
  State<RitmoDaBandaApp> createState() => _RitmoDaBandaAppState();
}

class _RitmoDaBandaAppState extends State<RitmoDaBandaApp> {
  final api = BandApi();
  Map<String, dynamic>? user;
  bool registration = false;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Grupo Sem Apego',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: canvas, colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy)),
        home: user == null
            ? registration
                ? RegisterPage(api: api, onBack: () => setState(() => registration = false))
                : LoginPage(api: api, onLogin: (value) => setState(() => user = value), onRegister: () => setState(() => registration = true))
            : BandHomePage(api: api, user: user!, onLogout: () => setState(() => user = null)),
      );
}

class BandApi {
  BandApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  String? token;

  Future<dynamic> request(String path, {String method = 'GET', Map<String, dynamic>? body}) async {
    final uri = Uri.parse('$apiBaseUrl$path');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null) headers['Authorization'] = 'Bearer $token';
    final request = http.Request(method, uri)..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);
    final streamed = await _client.send(request).timeout(const Duration(seconds: 20));
    final response = await http.Response.fromStream(streamed);
    final data = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = data is Map ? data['detail']?.toString() : null;
      throw Exception(message ?? 'Falha na comunicação com o sistema (${response.statusCode}).');
    }
    return data;
  }

  Future<Map<String, dynamic>> login(String username, String password) async {
    final result = await request('/auth/login', method: 'POST', body: {'username': username, 'password': password}) as Map<String, dynamic>;
    token = result['access_token'] as String;
    return result['user'] as Map<String, dynamic>;
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.api, required this.onLogin, required this.onRegister});
  final BandApi api;
  final ValueChanged<Map<String, dynamic>> onLogin;
  final VoidCallback onRegister;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final username = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? error;

  Future<void> submit() async {
    setState(() { busy = true; error = null; });
    try { widget.onLogin(await widget.api.login(username.text.trim(), password.text)); }
    catch (e) { setState(() => error = e.toString().replaceFirst('Exception: ', '')); }
    finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Card(color: Colors.white, child: Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Icon(Icons.graphic_eq_rounded, size: 46, color: coral),
        const SizedBox(height: 8),
        const Text('Grupo Sem Apego', textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Entre para ver a agenda da banda', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 24),
        TextField(controller: username, decoration: const InputDecoration(labelText: 'Usuário', border: OutlineInputBorder()), textInputAction: TextInputAction.next),
        const SizedBox(height: 12),
        TextField(controller: password, decoration: const InputDecoration(labelText: 'Senha', border: OutlineInputBorder()), obscureText: true, onSubmitted: (_) => submit()),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 18),
        FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Entrando…' : 'Entrar')),
        TextButton(onPressed: widget.onRegister, child: const Text('Solicitar acesso à banda')),
      ]))))));
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.api, required this.onBack});
  final BandApi api;
  final VoidCallback onBack;
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  final instrument = TextEditingController();
  final username = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? message;
  bool success = false;

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() { busy = true; message = null; });
    try {
      final result = await widget.api.request('/auth/register', method: 'POST', body: {'full_name': name.text.trim(), 'phone': phone.text.trim(), 'instrument': instrument.text.trim(), 'username': username.text.trim(), 'password': password.text});
      setState(() { success = true; message = result['message'].toString(); });
    } catch (e) { setState(() { success = false; message = e.toString().replaceFirst('Exception: ', ''); }); }
    finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Solicitar acesso'), leading: IconButton(onPressed: widget.onBack, icon: const Icon(Icons.arrow_back))), body: ListView(padding: const EdgeInsets.all(20), children: [
        const Text('O produtor aprovará seu cadastro e definirá seu perfil.', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 18),
        Form(key: form, child: Column(children: [
          _field(name, 'Nome completo'), _field(phone, 'Telefone'), _field(instrument, 'Instrumento ou função', required: false), _field(username, 'Usuário'), _field(password, 'Senha (mínimo 10 caracteres)', obscure: true, minLength: 10),
        ])),
        if (message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(message!, style: TextStyle(color: success ? Colors.green.shade800 : Colors.red))),
        FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Enviando…' : 'Enviar cadastro')),
      ]));

  Widget _field(TextEditingController controller, String label, {bool required = true, bool obscure = false, int minLength = 2}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextFormField(controller: controller, obscureText: obscure, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()), validator: (value) { if (!required && (value == null || value.isEmpty)) return null; if (value == null || value.trim().length < minLength) return 'Informe pelo menos $minLength caracteres'; return null; }));
}

class BandHomePage extends StatefulWidget {
  const BandHomePage({super.key, required this.api, required this.user, required this.onLogout});
  final BandApi api;
  final Map<String, dynamic> user;
  final VoidCallback onLogout;
  @override
  State<BandHomePage> createState() => _BandHomePageState();
}

class _BandHomePageState extends State<BandHomePage> {
  int tab = 0;
  bool loading = true;
  String? error;
  Map<String, dynamic>? dashboard;
  List<Map<String, dynamic>> events = [];
  bool get canManage => widget.user['role'] == 'producer' || widget.user['role'] == 'artist';

  @override
  void initState() { super.initState(); refresh(); }

  Future<void> refresh() async {
    setState(() { loading = true; error = null; });
    try {
      final results = await Future.wait([widget.api.request('/dashboard'), widget.api.request('/events')]);
      dashboard = results[0] as Map<String, dynamic>;
      events = (results[1] as List).cast<Map<String, dynamic>>();
    } catch (e) { error = e.toString().replaceFirst('Exception: ', ''); }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Grupo Sem Apego', style: TextStyle(fontWeight: FontWeight.w800)), actions: [IconButton(tooltip: 'Sair', onPressed: widget.onLogout, icon: const Icon(Icons.logout_rounded))]),
        body: loading ? const Center(child: CircularProgressIndicator()) : error != null ? _errorView() : RefreshIndicator(onRefresh: refresh, child: IndexedStack(index: tab, children: [_home(), _calendar(), _profile()])),
        floatingActionButton: canManage && tab == 1 ? FloatingActionButton.extended(onPressed: () => editEvent(), icon: const Icon(Icons.add), label: const Text('Evento')) : null,
        bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (value) => setState(() => tab = value), destinations: const [NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Início'), NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Agenda'), NavigationDestination(icon: Icon(Icons.person_outline), label: 'Conta')]),
      );

  Widget _errorView() => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(error!, textAlign: TextAlign.center), const SizedBox(height: 12), FilledButton(onPressed: refresh, child: const Text('Tentar novamente'))])));

  Widget _home() {
    final next = dashboard?['next_event'] as Map<String, dynamic>?;
    final summary = (dashboard?['confirmations'] as Map?)?.cast<String, dynamic>() ?? {};
    return ListView(padding: const EdgeInsets.all(18), children: [
      Text('Olá, ${widget.user['full_name']}', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: ink)),
      const Text('Agenda e confirmações da banda', style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 18),
      Row(children: [Expanded(child: _stat('${dashboard?['member_count'] ?? 0}', 'Integrantes')), const SizedBox(width: 10), Expanded(child: _stat('${summary['going'] ?? 0}', 'Confirmados'))]),
      const SizedBox(height: 22),
      const Text('Próximo evento', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      if (next == null) const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('Ainda não há eventos futuros.')))
      else _eventCard(next, featured: true),
      const SizedBox(height: 18),
      const Text('Agenda', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      ...events.where((event) => event['event_date'].toString().compareTo(DateTime.now().toIso8601String().substring(0, 10)) >= 0).take(3).map((event) => _eventCard(event)),
    ]);
  }

  Widget _calendar() => ListView(padding: const EdgeInsets.all(18), children: [const Text('Calendário da banda', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink)), const SizedBox(height: 12), if (events.isEmpty) const Text('Nenhum evento cadastrado.') else ...events.map((event) => _eventCard(event))]);

  Widget _profile() => ListView(padding: const EdgeInsets.all(20), children: [
        const CircleAvatar(radius: 34, backgroundColor: Color(0xFFE9EDF5), child: Icon(Icons.person, color: navy, size: 34)),
        const SizedBox(height: 12),
        Text(widget.user['full_name'].toString(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: ink)),
        Text('${widget.user['role']} · ${widget.user['instrument'] ?? 'Banda'}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 24),
        OutlinedButton.icon(onPressed: widget.onLogout, icon: const Icon(Icons.logout), label: const Text('Sair da conta')),
      ]);

  Widget _stat(String value, String label) => Card(color: Colors.white, child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink)), Text(label, style: const TextStyle(color: Colors.black54))])));

  Widget _eventCard(Map<String, dynamic> event, {bool featured = false}) => Card(color: Colors.white, child: ListTile(
        leading: CircleAvatar(backgroundColor: const Color(0xFFF8E8E1), child: Icon(event['event_type'] == 'show' ? Icons.mic : Icons.music_note, color: coral)),
        title: Text(event['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${event['event_type'] == 'show' ? 'Show' : 'Ensaio'} · ${event['event_date']} · ${event['start_time'].toString().substring(0, 5)}${event['soundcheck_time'] == null ? '' : '\nPassagem de som ${event['soundcheck_time'].toString().substring(0, 5)}'}'),
        isThreeLine: event['soundcheck_time'] != null,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showEvent(event),
      ));

  Future<void> showEvent(Map<String, dynamic> event) async {
    String status = 'pending';
    final userHasMember = widget.user['member_id'] != null;
    try { final data = await widget.api.request('/events/${event['id']}/attendance/me'); status = data['status'] ?? 'pending'; } catch (_) {}
    if (!mounted) return;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (context) => Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(event['title'].toString(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 10),
          Text('Data: ${event['event_date']}'),
          Text('Horário do show/ensaio: ${event['start_time'].toString().substring(0, 5)}'),
          if (event['soundcheck_time'] != null) Text('Passagem de som: ${event['soundcheck_time'].toString().substring(0, 5)}'),
          Text('Local: ${event['location']}'),
          if ((event['notes'] ?? '').toString().isNotEmpty) Text('Observações: ${event['notes']}'),
          const SizedBox(height: 14),
          if (userHasMember) Wrap(spacing: 10, children: [FilledButton.icon(onPressed: () async { await respond(event['id'] as int, 'going'); if (context.mounted) Navigator.pop(context); }, icon: const Icon(Icons.check), label: const Text('Vou')), OutlinedButton.icon(onPressed: () async { await respond(event['id'] as int, 'unavailable'); if (context.mounted) Navigator.pop(context); }, icon: const Icon(Icons.close), label: const Text('Não poderei'))]),
          Text('Sua confirmação: ${status == 'going' ? 'Vou' : status == 'unavailable' ? 'Não poderei' : 'Pendente'}'),
          if (canManage) Wrap(spacing: 8, children: [
            TextButton(onPressed: () { Navigator.pop(context); editEvent(event); }, child: const Text('Editar evento')),
            TextButton(onPressed: () => viewAttendance(event), child: const Text('Ver presenças')),
            TextButton(onPressed: () async {
              final remove = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(title: const Text('Excluir evento?'), content: Text('Deseja excluir “${event['title']}”?'), actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Excluir'))]));
              if (remove != true) return;
              try { await widget.api.request('/events/${event['id']}', method: 'DELETE'); if (context.mounted) Navigator.pop(context); await refresh(); }
              catch (e) { if (mounted) ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(content: Text(e.toString()))); }
            }, child: const Text('Excluir evento', style: TextStyle(color: Colors.red))),
          ]),
        ])));
  }

  Future<void> viewAttendance(Map<String, dynamic> event) async {
    try {
      final rows = (await widget.api.request('/events/${event['id']}/attendance') as List).cast<Map<String, dynamic>>();
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (context) => AlertDialog(title: Text('Presenças · ${event['title']}'), content: SizedBox(width: 420, child: rows.isEmpty ? const Text('Nenhum integrante ativo cadastrado.') : ListView(shrinkWrap: true, children: rows.map((row) => ListTile(title: Text(row['full_name'].toString()), subtitle: Text(row['instrument']?.toString() ?? ''), trailing: Text(row['status'] == 'going' ? 'Vai' : row['status'] == 'unavailable' ? 'Não vai' : 'Pendente'))).toList())), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))]));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  Future<void> respond(int eventId, String status) async {
    try { await widget.api.request('/events/$eventId/attendance/me', method: 'PUT', body: {'status': status}); await refresh(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  Future<void> editEvent([Map<String, dynamic>? existing]) async {
    final result = await showDialog<Map<String, dynamic>>(context: context, builder: (context) => EventEditor(event: existing));
    if (result == null) return;
    try {
      await widget.api.request(existing == null ? '/events' : '/events/${existing['id']}', method: existing == null ? 'POST' : 'PATCH', body: result);
      await refresh();
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }
}

class EventEditor extends StatefulWidget {
  const EventEditor({super.key, this.event});
  final Map<String, dynamic>? event;
  @override
  State<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<EventEditor> {
  final formKey = GlobalKey<FormState>();
  late final title = TextEditingController(text: widget.event?['title']?.toString());
  late final date = TextEditingController(text: widget.event?['event_date']?.toString());
  late final start = TextEditingController(text: widget.event?['start_time']?.toString().substring(0, 5));
  late final soundcheck = TextEditingController(text: widget.event?['soundcheck_time']?.toString().substring(0, 5));
  late final location = TextEditingController(text: widget.event?['location']?.toString());
  late final notes = TextEditingController(text: widget.event?['notes']?.toString());
  String eventType = 'show';
  @override
  void initState() { super.initState(); eventType = widget.event?['event_type']?.toString() ?? 'show'; }
  @override
  Widget build(BuildContext context) => AlertDialog(title: Text(widget.event == null ? 'Novo evento' : 'Editar evento'), content: SizedBox(width: 460, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: title, decoration: const InputDecoration(labelText: 'Nome'), validator: required),
        DropdownButtonFormField<String>(value: eventType, decoration: const InputDecoration(labelText: 'Tipo'), items: const [DropdownMenuItem(value: 'show', child: Text('Show')), DropdownMenuItem(value: 'rehearsal', child: Text('Ensaio'))], onChanged: (value) => setState(() => eventType = value ?? 'show')),
        TextFormField(controller: date, decoration: const InputDecoration(labelText: 'Data (AAAA-MM-DD)'), validator: required),
        TextFormField(controller: start, decoration: const InputDecoration(labelText: 'Horário de início (HH:MM)'), validator: required),
        if (eventType == 'show') TextFormField(controller: soundcheck, decoration: const InputDecoration(labelText: 'Passagem de som (HH:MM)')),
        TextFormField(controller: location, decoration: const InputDecoration(labelText: 'Endereço/local'), validator: required),
        TextFormField(controller: notes, decoration: const InputDecoration(labelText: 'Observações'), maxLines: 2),
      ])))), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')), FilledButton(onPressed: () { if (!formKey.currentState!.validate()) return; Navigator.pop(context, {'title': title.text.trim(), 'event_type': eventType, 'event_date': date.text.trim(), 'start_time': start.text.trim(), 'soundcheck_time': eventType == 'show' ? (soundcheck.text.trim().isEmpty ? null : soundcheck.text.trim()) : null, 'location': location.text.trim(), 'notes': notes.text.trim().isEmpty ? null : notes.text.trim()}); }, child: const Text('Salvar'))]);

  String? required(String? value) => value == null || value.trim().isEmpty ? 'Campo obrigatório' : null;
}
