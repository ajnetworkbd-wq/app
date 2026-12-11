import 'package:flutter/material.dart';
import 'mikrotik_api.dart';
import 'models.dart';
import 'state.dart';

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

Color _statusColor(OnuStatus s) =>
    s == OnuStatus.online ? Colors.green : s == OnuStatus.los ? Colors.red : Colors.grey;

// ───────────────────────── Shell ─────────────────────────
class HomeShell extends StatefulWidget {
  final AppState state;
  const HomeShell(this.state, {super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    widget.state.startAutoRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final pages = [OltsTab(s), AlertsTab(s), RoutersTab(s)];
        final fabs = [
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddOltScreen(s))),
          null,
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddRouterScreen(s))),
        ];
        return Scaffold(
          appBar: AppBar(
            title: const Text('AJ Network'),
            actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: s.refreshAll)],
          ),
          body: pages[tab],
          floatingActionButton: fabs[tab] == null
              ? null
              : FloatingActionButton(onPressed: fabs[tab], child: const Icon(Icons.add)),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [
              const NavigationDestination(icon: Icon(Icons.dns_outlined), label: 'OLT'),
              NavigationDestination(
                icon: Badge(isLabelVisible: s.alerts.isNotEmpty, label: Text('${s.alerts.length}'),
                    child: const Icon(Icons.warning_amber_outlined)),
                label: 'Alerts',
              ),
              const NavigationDestination(icon: Icon(Icons.router_outlined), label: 'MikroTik'),
            ],
          ),
        );
      },
    );
  }
}

// ───────────────────────── OLT tab ─────────────────────────
class OltsTab extends StatelessWidget {
  final AppState s;
  const OltsTab(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    if (s.olts.isEmpty) return const Center(child: Text('কোনো OLT নেই। + চেপে যোগ করুন।'));
    return ListView(
      children: [
        for (final o in s.olts)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ListTile(
              leading: s.loading.contains(o.id)
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(s.errors.containsKey(o.id) ? Icons.error_outline : Icons.dns,
                      color: s.errors.containsKey(o.id) ? Colors.red : null),
              title: Text(o.name),
              subtitle: Text(s.errors[o.id] != null
                  ? 'Error: ${s.errors[o.id]}'
                  : '${o.host} • ${s.onlineCount(o)}/${(s.onus[o.id] ?? []).length} online'),
              trailing: PopupMenuButton<String>(
                onSelected: (v) => v == 'del' ? s.removeOlt(o) : s.refresh(o),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'ref', child: Text('Refresh')),
                  PopupMenuItem(value: 'del', child: Text('Delete')),
                ],
              ),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => OnuListScreen(s, o))),
            ),
          ),
      ],
    );
  }
}

class OnuListScreen extends StatefulWidget {
  final AppState s;
  final Olt olt;
  const OnuListScreen(this.s, this.olt, {super.key});
  @override
  State<OnuListScreen> createState() => _OnuListScreenState();
}

class _OnuListScreenState extends State<OnuListScreen> {
  String q = '';
  String filter = 'All';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.s,
      builder: (context, _) {
        final all = widget.s.onus[widget.olt.id] ?? [];
        final list = all.where((u) {
          final okQ = q.isEmpty || u.mac.toLowerCase().contains(q) || u.name.toLowerCase().contains(q) || u.port.contains(q);
          final okF = switch (filter) {
            'Online' => u.status == OnuStatus.online,
            'Offline' => u.status == OnuStatus.offline,
            'LOS' => u.status == OnuStatus.los,
            'Weak' => u.weak,
            _ => true,
          };
          return okQ && okF;
        }).toList();
        return Scaffold(
          appBar: AppBar(title: Text(widget.olt.name)),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'MAC / নাম / পোর্ট', border: OutlineInputBorder()),
                onChanged: (v) => setState(() => q = v.toLowerCase()),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                for (final f in ['All', 'Online', 'Offline', 'LOS', 'Weak'])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(label: Text(f), selected: filter == f, onSelected: (_) => setState(() => filter = f)),
                  ),
              ]),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => widget.s.refresh(widget.olt),
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final u = list[i];
                    return ListTile(
                      leading: Icon(Icons.circle, size: 14, color: _statusColor(u.status)),
                      title: Text('${u.name}  (${u.port})'),
                      subtitle: Text(u.mac),
                      trailing: u.rx == null
                          ? Text(u.status == OnuStatus.los ? 'LOS' : '—')
                          : Text('${u.rx!.toStringAsFixed(1)} dBm',
                              style: TextStyle(color: u.weak ? Colors.orange : null, fontWeight: FontWeight.bold)),
                    );
                  },
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}

// ───────────────────────── Alerts tab ─────────────────────────
class AlertsTab extends StatelessWidget {
  final AppState s;
  const AlertsTab(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    final a = s.alerts;
    if (a.isEmpty) return const Center(child: Text('✅ কোনো অ্যালার্ট নেই'));
    return ListView(children: [
      for (final i in a)
        ListTile(
          leading: Icon(i.onu.status == OnuStatus.los ? Icons.link_off : Icons.signal_cellular_alt_1_bar,
              color: i.onu.status == OnuStatus.los ? Colors.red : Colors.orange),
          title: Text(i.onu.status == OnuStatus.los ? 'LOS – ${i.onu.name}' : 'Weak signal – ${i.onu.name}'),
          subtitle: Text('${i.olt.name} • ${i.onu.port} • ${i.onu.mac}'),
          trailing: i.onu.rx == null ? null : Text('${i.onu.rx!.toStringAsFixed(1)} dBm'),
        ),
    ]);
  }
}

// ───────────────────────── Routers ─────────────────────────
class RoutersTab extends StatelessWidget {
  final AppState s;
  const RoutersTab(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    if (s.routers.isEmpty) return const Center(child: Text('কোনো MikroTik রাউটার নেই। + চেপে যোগ করুন।'));
    return ListView(children: [
      for (final r in s.routers)
        ListTile(
          leading: const Icon(Icons.router),
          title: Text(r.name),
          subtitle: Text('${r.host}:${r.port}'),
          trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => s.removeRouter(r)),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RouterDetailScreen(r))),
        ),
    ]);
  }
}

class RouterDetailScreen extends StatelessWidget {
  final RouterCfg r;
  const RouterDetailScreen(this.r, {super.key});

  Future<(Map<String, String>, List<Map<String, String>>)> _load() async {
    final api = MikroTikApi(r);
    final res = await api.resource();
    final ifs = await MikroTikApi(r).interfaces();
    return (res, ifs);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(r.name)),
        body: FutureBuilder(
          future: _load(),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return Padding(padding: const EdgeInsets.all(16), child: Text('সংযোগ ব্যর্থ: ${snap.error}\n\nRouterOS-এ API সার্ভিস চালু আছে কিনা দেখুন: /ip service enable api'));
            final (res, ifs) = snap.data!;
            return ListView(children: [
              ListTile(title: const Text('Board'), subtitle: Text('${res['board-name']}  •  RouterOS ${res['version']}')),
              ListTile(title: const Text('Uptime'), subtitle: Text(res['uptime'] ?? '-')),
              ListTile(title: const Text('CPU load'), subtitle: Text('${res['cpu-load']}%')),
              const Divider(),
              for (final i in ifs)
                ListTile(
                  leading: Icon(Icons.circle, size: 12, color: i['running'] == 'true' ? Colors.green : Colors.grey),
                  title: Text(i['name'] ?? ''),
                  subtitle: Text(i['type'] ?? ''),
                ),
            ]);
          },
        ),
      );
}

// ───────────────────────── Forms ─────────────────────────
Widget _field(TextEditingController c, String label, {bool pw = false, bool num = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        obscureText: pw,
        keyboardType: num ? TextInputType.number : null,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        validator: (v) => (v == null || v.trim().isEmpty) && !pw ? 'দিতে হবে' : null,
      ),
    );

class AddOltScreen extends StatefulWidget {
  final AppState s;
  const AddOltScreen(this.s, {super.key});
  @override
  State<AddOltScreen> createState() => _AddOltScreenState();
}

class _AddOltScreenState extends State<AddOltScreen> {
  final key = GlobalKey<FormState>();
  final name = TextEditingController(), host = TextEditingController(),
      port = TextEditingController(text: '23'), user = TextEditingController(text: 'admin'),
      pass = TextEditingController(), cmd = TextEditingController(text: 'show onu info');
  String mode = 'demo';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('OLT যোগ করুন')),
        body: Form(
          key: key,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'demo', label: Text('Demo')),
                ButtonSegment(value: 'telnet', label: Text('Telnet')),
              ],
              selected: {mode},
              onSelectionChanged: (v) => setState(() => mode = v.first),
            ),
            const SizedBox(height: 16),
            _field(name, 'OLT নাম'),
            _field(host, 'IP / Host'),
            _field(port, 'Telnet port', num: true),
            _field(user, 'Username'),
            _field(pass, 'Password', pw: true),
            _field(cmd, 'ONU list command'),
            FilledButton(
              onPressed: () async {
                if (!key.currentState!.validate()) return;
                await widget.s.addOlt(Olt(
                  id: _id(), name: name.text.trim(), host: host.text.trim(),
                  port: int.tryParse(port.text) ?? 23, username: user.text.trim(),
                  password: pass.text, mode: mode, command: cmd.text.trim(),
                ));
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('সেভ করুন'),
            ),
          ]),
        ),
      );
}

class AddRouterScreen extends StatefulWidget {
  final AppState s;
  const AddRouterScreen(this.s, {super.key});
  @override
  State<AddRouterScreen> createState() => _AddRouterScreenState();
}

class _AddRouterScreenState extends State<AddRouterScreen> {
  final key = GlobalKey<FormState>();
  final name = TextEditingController(), host = TextEditingController(),
      port = TextEditingController(text: '8728'), user = TextEditingController(text: 'admin'),
      pass = TextEditingController();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('MikroTik রাউটার যোগ করুন')),
        body: Form(
          key: key,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            _field(name, 'রাউটার নাম'),
            _field(host, 'IP / Host'),
            _field(port, 'API port', num: true),
            _field(user, 'Username'),
            _field(pass, 'Password', pw: true),
            FilledButton(
              onPressed: () async {
                if (!key.currentState!.validate()) return;
                await widget.s.addRouter(RouterCfg(
                  id: _id(), name: name.text.trim(), host: host.text.trim(),
                  port: int.tryParse(port.text) ?? 8728, username: user.text.trim(), password: pass.text,
                ));
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('সেভ করুন'),
            ),
          ]),
        ),
      );
}
