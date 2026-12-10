// Rainer Cruz - matricula 2025-0061
// Modulo IV: mis facturas (lista paginada, detalle, PDF, compartir, mapa)
// y estado DGII con consulta cada 3 s hasta que es_final sea true.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import '../api.dart';
import '../config.dart';
import '../fields.dart';
import '../util.dart';
import '../widgets.dart';

String _numero(Map m) =>
    (pick(m, ['ncf', 'encf', 'numero', 'ecf', 'numero_ecf', 'id']) ?? '').toString();
String _estado(Map m) => (pick(m, ['estado', 'estado_dgii']) ?? '').toString();
String _cliente(Map m) {
  final rec = m['receptor'];
  if (rec is Map && (rec['razon_social'] ?? '').toString().isNotEmpty) {
    return rec['razon_social'].toString();
  }
  final c = pick(m, ['cliente', 'cliente_nombre']);
  if (c is Map) return title(c);
  return (c ?? pick(m, ['tipo_ecf']) ?? '').toString();
}

class InvoicesPage extends StatefulWidget {
  const InvoicesPage({super.key});
  @override
  State<InvoicesPage> createState() => _InvoicesPageState();
}

class _InvoicesPageState extends State<InvoicesPage> with AutomaticKeepAliveClientMixin {
  final _scroll = ScrollController();
  final List<Map<String, dynamic>> items = [];
  int page = 1;
  bool loading = true, more = true, loadingMore = false;
  String? error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) {
        _loadMore();
      }
    });
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _fetch(int p) =>
      Api.i.list('/facturas', query: {F.pageParam: p, F.limitParam: kPageSize});

  Future<void> _reload() async {
    setState(() {
      loading = true;
      error = null;
      page = 1;
      more = true;
      items.clear();
    });
    try {
      final r = await _fetch(1);
      items.addAll(r);
      more = r.length >= kPageSize;
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _loadMore() async {
    if (!more || loadingMore || loading) return;
    setState(() => loadingMore = true);
    try {
      final r = await _fetch(page + 1);
      final ids = items.map((e) => e['id']).toSet();
      final nuevos = r.where((e) => !ids.contains(e['id'])).toList();
      if (nuevos.isEmpty) {
        more = false;
      } else {
        page++;
        items.addAll(nuevos);
        more = r.length >= kPageSize;
      }
    } catch (e) {
      showError(e);
      more = false;
    }
    if (mounted) setState(() => loadingMore = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mis facturas'), actions: [
        IconButton(
            tooltip: 'Mapa',
            icon: const Icon(Icons.map_outlined),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => InvoicesMapScreen(items: items)))),
      ]),
      body: loading
          ? const Loading()
          : error != null
              ? ErrorView(error!, _reload)
              : items.isEmpty
                  ? const Empty('Todavia no has emitido facturas.')
                  : RefreshIndicator(
                      onRefresh: _reload,
                      child: ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                        itemCount: items.length + (loadingMore ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i >= items.length) {
                            return const Padding(
                                padding: EdgeInsets.all(16), child: Loading());
                          }
                          final m = items[i];
                          final est = _estado(m);
                          return Card(
                            child: ListTile(
                              title: Text(_numero(m)),
                              subtitle: Text(
                                  '${_cliente(m)}\n${money(pick(m, ['total', 'monto_total']))}'),
                              isThreeLine: true,
                              trailing: est.isEmpty
                                  ? null
                                  : Chip(
                                      label: Text(est, style: const TextStyle(fontSize: 11)),
                                      backgroundColor: estadoColor(est).withOpacity(0.15),
                                      side: BorderSide.none),
                              onTap: () async {
                                await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => InvoiceDetailScreen(id: '${m['id']}')));
                                _reload();
                              },
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

class InvoicesMapScreen extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  const InvoicesMapScreen({super.key, required this.items});
  @override
  State<InvoicesMapScreen> createState() => _InvoicesMapScreenState();
}

class _InvoicesMapScreenState extends State<InvoicesMapScreen> {
  List<Map<String, dynamic>> all = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Carga todas las paginas (hasta 10) para poner un marcador por factura.
  Future<void> _load() async {
    final acc = <Map<String, dynamic>>[];
    try {
      for (var p = 1; p <= 10; p++) {
        final r = await Api.i.list('/facturas', query: {F.pageParam: p, F.limitParam: 50});
        final ids = acc.map((e) => e['id']).toSet();
        final nuevos = r.where((e) => !ids.contains(e['id'])).toList();
        if (nuevos.isEmpty) break;
        acc.addAll(nuevos);
        if (r.length < 50) break;
      }
    } catch (e) {
      showError(e);
      acc
        ..clear()
        ..addAll(widget.items);
    }
    if (mounted) {
      setState(() {
        all = acc;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pts = <Map<String, dynamic>, LatLng>{};
    for (final m in all) {
      final lat = double.tryParse('${deepPick(m, ['latitud', 'lat'])}');
      final lon = double.tryParse('${deepPick(m, ['longitud', 'lng', 'lon'])}');
      if (lat != null && lon != null) pts[m] = LatLng(lat, lon);
    }
    return Scaffold(
      appBar: AppBar(title: Text('Mapa (${pts.length})')),
      body: loading
          ? const Loading()
          : pts.isEmpty
              ? const Empty('Ninguna factura tiene ubicacion.')
              : FlutterMap(
                  options: MapOptions(
                      initialCenter: pts.values.first,
                      initialZoom: 12,
                      initialCameraFit: pts.length > 1
                          ? CameraFit.coordinates(
                              coordinates: pts.values.toList(),
                              padding: const EdgeInsets.all(48))
                          : null),
                  children: [
                    TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.itla.facturaapp'),
                    MarkerLayer(markers: [
                      for (final e in pts.entries)
                        Marker(
                          point: e.value,
                          width: 40,
                          height: 40,
                          child: GestureDetector(
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        InvoiceDetailScreen(id: '${e.key['id']}'))),
                            child: Tooltip(
                              message: '${_numero(e.key)} - ${money(pick(e.key, ['total', 'monto_total']))}',
                              child: const Icon(Icons.location_on, color: Colors.red, size: 40),
                            ),
                          ),
                        ),
                    ]),
                    const RichAttributionWidget(attributions: [
                      TextSourceAttribution('OpenStreetMap contributors'),
                    ]),
                  ],
                ),
    );
  }
}

class InvoiceDetailScreen extends StatefulWidget {
  final String id;
  final Map<String, dynamic>? emitResponse;
  const InvoiceDetailScreen({super.key, required this.id, this.emitResponse});
  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  Map<String, dynamic> data = {};
  Map<String, dynamic> estadoResp = {};
  bool loading = true;
  String? error;
  Timer? _poll;
  bool polling = false;
  int _pollCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  bool get _final => estadoResp['es_final'] == true || data['es_final'] == true;

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await Api.i.get('/facturas/${widget.id}');
      data = r['factura'] is Map ? Map<String, dynamic>.from(r['factura']) : r;
      await _checkEstado();
      if (!_final) _startPolling();
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _checkEstado() async {
    try {
      estadoResp = await Api.i.get('/facturas/${widget.id}/estado');
    } catch (e) {
      if (e is ApiException && e.status == 429) {
        showError(e);
      }
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _pollCount = 0;
    setState(() => polling = true);
    _poll = Timer.periodic(const Duration(seconds: 3), (t) async {
      _pollCount++;
      await _checkEstado();
      if (!mounted) return;
      setState(() {});
      if (_final || _pollCount >= 40) {
        t.cancel();
        setState(() => polling = false);
        if (_final) {
          try {
            final r = await Api.i.get('/facturas/${widget.id}');
            if (mounted) {
              setState(() => data = r['factura'] is Map ? Map<String, dynamic>.from(r['factura']) : r);
            }
          } catch (_) {}
        }
      }
    });
  }

  Future<void> _share() async {
    try {
      final r = await Api.i.post('/facturas/${widget.id}/compartir');
      final link = deepPick(r, ['url', 'enlace', 'link', 'url_publica']);
      if (link == null) throw ApiException('El API no devolvio un enlace.');
      await Share.share('Factura ${_numero(data)}: ${absUrl(link.toString())}');
    } catch (e) {
      showError(e);
    }
  }

  Future<void> _attach(ImageSource src) async {
    try {
      final x = await ImagePicker().pickImage(source: src, maxWidth: 1280, imageQuality: 70);
      if (x == null) return;
      await Api.i.upload('/facturas/${widget.id}/adjuntos', 'archivo', x.path);
      toast('Adjunto subido');
      _load();
    } catch (e) {
      showError(e);
    }
  }

  void _attachSheet() {
    showModalBottomSheet(
        context: context,
        builder: (_) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(
                    leading: const Icon(Icons.photo_camera),
                    title: const Text('Tomar foto'),
                    onTap: () {
                      Navigator.pop(context);
                      _attach(ImageSource.camera);
                    }),
                ListTile(
                    leading: const Icon(Icons.photo_library),
                    title: const Text('Galeria'),
                    onTap: () {
                      Navigator.pop(context);
                      _attach(ImageSource.gallery);
                    }),
              ]),
            ));
  }

  Future<void> _creditNote() async {
    final motivo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nota de credito'),
        content: TextField(
            controller: motivo,
            decoration: const InputDecoration(labelText: 'Motivo')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Emitir')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
      final r = await Api.i.post('/facturas/${widget.id}/nota-credito', {
        'codigo_modificacion': 1,
        'motivo': motivo.text.trim().isEmpty ? 'Anulacion de factura' : motivo.text.trim(),
        'latitud': pos.latitude,
        'longitud': pos.longitude,
      });
      final nid = deepPick(r, ['id', 'nota_id', 'factura_id']);
      toast('Nota de credito emitida');
      if (nid != null && mounted) {
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => InvoiceDetailScreen(id: nid.toString())));
      }
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final est = (pick(estadoResp, ['estado', 'estado_dgii']) ?? _estado(data)).toString();
    final msg = pick(estadoResp, ['mensaje', 'mensaje_dgii', 'detalle']) ??
        pick(data, ['mensaje_dgii', 'mensaje']);
    final items = (data['items'] ?? data['detalle'] ?? data['lineas']);
    return Scaffold(
      appBar: AppBar(title: Text('Factura ${_numero(data)}')),
      body: loading
          ? const Loading()
          : error != null
              ? ErrorView(error!, _load)
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Card(
                    child: ListTile(
                      leading: polling
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Icon(Icons.verified, color: estadoColor(est)),
                      title: Text(est.isEmpty ? 'Sin estado' : est),
                      subtitle: Text([
                        if (msg != null) msg.toString(),
                        if (polling) 'Consultando a la DGII cada 3 s...',
                        if (_final) 'Estado final',
                      ].join('\n')),
                    ),
                  ),
                  if (widget.emitResponse != null)
                    ExpansionTile(
                      title: const Text('Respuesta de la DGII al emitir'),
                      children: [
                        Padding(
                            padding: const EdgeInsets.all(12),
                            child: SelectableText(widget.emitResponse.toString()))
                      ],
                    ),
                  const SizedBox(height: 8),
                  _kv('Tipo', pick(data, ['tipo_ecf', 'tipo'])),
                  _kv('Cliente', _cliente(data)),
                  _kv('Fecha', pick(data, ['fecha', 'fecha_emision', 'creado'])),
                  const Divider(),
                  if (items is List)
                    for (final it in items.whereType<Map>())
                      ListTile(
                        dense: true,
                        title: Text((pick(it, ['descripcion', 'nombre']) ?? '').toString()),
                        subtitle: Text(
                            '${pick(it, ['cantidad']) ?? ''} x ${money(pick(it, ['precio_unitario', 'precio']))}'),
                        trailing: Text(money(pick(it, ['total', 'monto', 'subtotal']))),
                      ),
                  const Divider(),
                  _kv('Subtotal', money(deepPick(data, ['subtotal', 'monto_gravado']))),
                  _kv('ITBIS', money(deepPick(data, ['itbis', 'total_itbis']))),
                  _kv('Total', money(deepPick(data, ['total', 'monto_total'])), bold: true),
                  const SizedBox(height: 16),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton.icon(
                        onPressed: () async {
                          try {
                            await Api.i.openPdf(widget.id);
                          } catch (e) {
                            showError(e);
                          }
                        },
                        icon: const Icon(Icons.picture_as_pdf),
                        label: const Text('PDF')),
                    OutlinedButton.icon(
                        onPressed: _share,
                        icon: const Icon(Icons.share),
                        label: const Text('Compartir')),
                    OutlinedButton.icon(
                        onPressed: _attachSheet,
                        icon: const Icon(Icons.attach_file),
                        label: const Text('Adjuntar foto')),
                    OutlinedButton.icon(
                        onPressed: _creditNote,
                        icon: const Icon(Icons.undo),
                        label: const Text('Nota de credito')),
                  ]),
                ]),
    );
  }

  Widget _kv(String k, dynamic v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k),
          Flexible(
              child: Text((v ?? '-').toString(),
                  textAlign: TextAlign.end,
                  style: TextStyle(fontWeight: bold ? FontWeight.bold : null))),
        ]),
      );
}
