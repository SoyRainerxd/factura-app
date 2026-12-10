// Rainer Cruz - matricula 2025-0061
// Navegacion principal, dashboard (modulo V) y perfil con foto (modulo VI).
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../config.dart';
import '../fields.dart';
import '../util.dart';
import '../widgets.dart';
import 'auth.dart';
import 'catalog.dart';
import 'content.dart';
import 'invoice_new.dart';
import 'invoices.dart';
import 'qr.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const DashboardPage(),
      const InvoicesPage(),
      const CatalogPage(),
      const CommunityPage(),
      const ProfilePage(),
    ];
    return Scaffold(
      body: IndexedStack(index: _i, children: pages),
      floatingActionButton: _i <= 1
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const NewInvoiceScreen())),
              icon: const Icon(Icons.add),
              label: const Text('Nueva factura'))
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Facturas'),
          NavigationDestination(icon: Icon(Icons.people_outline), label: 'Catalogo'),
          NavigationDestination(icon: Icon(Icons.forum_outlined), label: 'Comunidad'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Perfil'),
        ],
      ),
    );
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool loading = true;
  String? error;
  Map<String, dynamic> stats = {};
  List<Map<String, dynamic>> recent = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      stats = await Api.i.get('/estadisticas');
      recent = await Api.i.list('/facturas',
          query: {F.pageParam: 1, F.limitParam: 10});
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final total = deepPick(stats, ['total', 'monto_total', 'total_facturado', 'total_general']);
    final itbis = deepPick(stats, ['itbis', 'total_itbis', 'monto_itbis']);
    final cant = deepPick(stats, ['cantidad', 'total_facturas', 'cantidad_facturas', 'facturas']);
    final bars = recent.reversed.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Resumen'), actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh))
      ]),
      body: loading
          ? const Loading()
          : error != null
              ? ErrorView(error!, _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    Row(children: [
                      _Kpi('Total facturado', money(total), Icons.attach_money),
                      const SizedBox(width: 8),
                      _Kpi('ITBIS', money(itbis), Icons.percent),
                    ]),
                    Row(children: [
                      _Kpi('Facturas', '${cant ?? recent.length}', Icons.receipt),
                    ]),
                    const SizedBox(height: 16),
                    Text('Ultimas facturas (total RD\$)',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    if (bars.isEmpty)
                      const Empty('Aun no hay facturas para graficar.')
                    else
                      SizedBox(
                        height: 220,
                        child: BarChart(BarChartData(
                          borderData: FlBorderData(show: false),
                          gridData: const FlGridData(show: true, drawVerticalLine: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(),
                            rightTitles: const AxisTitles(),
                            leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 48,
                                    getTitlesWidget: (v, m) => Text(
                                        v >= 1000 ? '${(v / 1000).toStringAsFixed(0)}k' : v.toStringAsFixed(0),
                                        style: const TextStyle(fontSize: 10)))),
                            bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (v, m) => Text('${v.toInt() + 1}',
                                        style: const TextStyle(fontSize: 10)))),
                          ),
                          barGroups: [
                            for (var i = 0; i < bars.length; i++)
                              BarChartGroupData(x: i, barRods: [
                                BarChartRodData(
                                    toY: toNum(deepPick(bars[i], ['total', 'monto_total'])),
                                    width: 14,
                                    color: Theme.of(context).colorScheme.primary,
                                    borderRadius: BorderRadius.circular(4))
                              ])
                          ],
                        )),
                      ),
                  ]),
                ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _Kpi(this.label, this.value, this.icon);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 6),
              Text(value, style: Theme.of(context).textTheme.titleLarge),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
      );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic> me = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await Api.i.get('/auth/me');
      me = r['usuario'] is Map ? Map<String, dynamic>.from(r['usuario']) : r;
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _photo(ImageSource src) async {
    try {
      final x = await ImagePicker()
          .pickImage(source: src, maxWidth: 1024, imageQuality: 70);
      if (x == null) return;
      await Api.i.upload('/auth/me/foto', 'foto', x.path);
      toast('Foto actualizada');
      await _load();
    } catch (e) {
      showError(e);
    }
  }

  void _pickSource() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Tomar foto'),
              onTap: () {
                Navigator.pop(context);
                _photo(ImageSource.camera);
              }),
          ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Elegir de la galeria'),
              onTap: () {
                Navigator.pop(context);
                _photo(ImageSource.gallery);
              }),
        ]),
      ),
    );
  }

  Future<void> _logout() async {
    if (!await confirm(context, 'Cerrar sesion?')) return;
    try {
      await Api.i.post('/auth/logout');
    } catch (_) {
      // Aunque falle la red, se cierra la sesion local.
    }
    await Api.i.clear();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final foto = absUrl(pick(me, ['foto', 'foto_url', 'avatar'])?.toString());
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: loading
          ? const Loading()
          : error != null
              ? ErrorView(error!, _load)
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Center(
                    child: GestureDetector(
                      onTap: _pickSource,
                      child: CircleAvatar(
                        radius: 52,
                        backgroundImage: foto.isEmpty
                            ? null
                            : NetworkImage(foto,
                                headers: {'Authorization': Api.i.token ?? kMatricula}),
                        child: foto.isEmpty ? const Icon(Icons.add_a_photo, size: 36) : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                      child: Text(title(me),
                          style: Theme.of(context).textTheme.titleLarge)),
                  Center(child: Text((pick(me, ['correo', 'email']) ?? '').toString())),
                  const SizedBox(height: 16),
                  ListTile(
                      leading: const Icon(Icons.qr_code_scanner),
                      title: const Text('Verificar factura por QR'),
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const QrScreen()))),
                  ListTile(
                      leading: const Icon(Icons.lock_reset),
                      title: const Text('Cambiar clave'),
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const ChangePasswordScreen()))),
                  ListTile(
                      leading: const Icon(Icons.logout),
                      title: const Text('Cerrar sesion'),
                      onTap: _logout),
                ]),
    );
  }
}
