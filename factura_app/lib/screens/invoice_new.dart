// Rainer Cruz - matricula 2025-0061
// Modulo III: emitir factura 31 / 32 con totales previos y ubicacion GPS real.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../api.dart';
import '../util.dart';
import '../widgets.dart';
import 'invoices.dart';

class _Line {
  final Map<String, dynamic>? producto; // null = item libre
  final String descripcion;
  final double precio;
  final double tasa;
  double cantidad;
  _Line({this.producto, required this.descripcion, required this.precio, required this.tasa, this.cantidad = 1});

  Map<String, dynamic> toJson() => producto != null
      ? {'producto_id': producto!['id'], 'cantidad': cantidad}
      : {
          'descripcion': descripcion,
          'cantidad': cantidad,
          'precio_unitario': precio,
          'tasa_itbis': tasa,
        };

  double get subtotal => precio * cantidad;
  double get itbis => subtotal * tasa / 100;
}

class NewInvoiceScreen extends StatefulWidget {
  const NewInvoiceScreen({super.key});
  @override
  State<NewInvoiceScreen> createState() => _NewInvoiceScreenState();
}

class _NewInvoiceScreenState extends State<NewInvoiceScreen> {
  String tipo = '32';
  Map<String, dynamic>? cliente;
  final List<_Line> lines = [];
  Map<String, dynamic>? totals;
  bool calculating = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  // Totales locales de respaldo si /facturas/calcular falla.
  double get _lSub => lines.fold(0.0, (a, l) => a + l.subtotal);
  double get _lItbis => lines.fold(0.0, (a, l) => a + l.itbis);

  Map<String, dynamic> _body({double? lat, double? lon}) => {
        'tipo_ecf': tipo,
        if (lat != null) 'latitud': lat,
        if (lon != null) 'longitud': lon,
        if (cliente != null) 'cliente_id': cliente!['id'],
        'items': lines.map((l) => l.toJson()).toList(),
      };

  void _recalc() {
    _debounce?.cancel();
    if (lines.isEmpty) {
      setState(() => totals = null);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 700), () async {
      setState(() => calculating = true);
      try {
        final r = await Api.i.post('/facturas/calcular', _body());
        if (mounted) setState(() => totals = r);
      } catch (e) {
        if (mounted) setState(() => totals = null);
        showError(e);
      }
      if (mounted) setState(() => calculating = false);
    });
  }

  Future<void> _pickCliente() async {
    final c = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _Picker(path: '/clientes', label: 'Cliente'),
    );
    if (c != null) setState(() => cliente = c);
  }

  Future<void> _addProducto() async {
    final p = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _Picker(path: '/productos', label: 'Producto'),
    );
    if (p == null) return;
    setState(() => lines.add(_Line(
        producto: p,
        descripcion: title(p),
        precio: toNum(pick(p, ['precio', 'precio_unitario'])),
        tasa: toNum(pick(p, ['tasa_itbis', 'itbis']) ?? 18))));
    _recalc();
  }

  Future<void> _addLibre() async {
    final d = TextEditingController();
    final p = TextEditingController();
    final key = GlobalKey<FormState>();
    double tasa = 18;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Item libre'),
          content: Form(
            key: key,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                  controller: d,
                  decoration: const InputDecoration(labelText: 'Descripcion'),
                  validator: notEmpty),
              const SizedBox(height: 8),
              TextFormField(
                  controller: p,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Precio unitario'),
                  validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Precio invalido'),
              const SizedBox(height: 8),
              DropdownButtonFormField<double>(
                value: tasa,
                decoration: const InputDecoration(labelText: 'ITBIS'),
                items: const [
                  DropdownMenuItem(value: 18, child: Text('18%')),
                  DropdownMenuItem(value: 16, child: Text('16%')),
                  DropdownMenuItem(value: 0, child: Text('Exento (0%)')),
                ],
                onChanged: (v) => setD(() => tasa = v ?? 18),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
                onPressed: () {
                  if (key.currentState!.validate()) Navigator.pop(ctx, true);
                },
                child: const Text('Agregar')),
          ],
        ),
      ),
    );
    if (ok == true) {
      setState(() => lines.add(_Line(
          descripcion: d.text.trim(), precio: double.parse(p.text), tasa: tasa)));
      _recalc();
    }
  }

  Future<Position> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw ApiException('Activa el GPS del telefono para emitir la factura.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      throw ApiException('Se necesita el permiso de ubicacion para emitir.');
    }
    return Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
  }

  Future<void> _emit() async {
    if (lines.isEmpty) {
      toast('Agrega al menos un item.');
      return;
    }
    if (tipo == '31' && cliente == null) {
      toast('La factura 31 (credito fiscal) requiere cliente con RNC.');
      return;
    }
    if (!await confirm(context, 'Emitir factura $tipo en TesteCF?')) return;
    try {
      final pos = await _position();
      final r = await Api.i.post('/facturas', _body(lat: pos.latitude, lon: pos.longitude));
      final id = deepPick(r, ['id', 'factura_id']);
      if (id == null) throw ApiException('Emitida, pero el API no devolvio el id.');
      if (!mounted) return;
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) => InvoiceDetailScreen(id: id.toString(), emitResponse: r)));
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = deepPick(totals, ['subtotal', 'monto_gravado', 'sub_total']) ?? _lSub;
    final itbis = deepPick(totals, ['itbis', 'total_itbis', 'monto_itbis']) ?? _lItbis;
    final total = deepPick(totals, ['total', 'monto_total']) ?? (_lSub + _lItbis);
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva factura')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: '31', label: Text('31 Credito fiscal')),
            ButtonSegment(value: '32', label: Text('32 Consumo')),
          ],
          selected: {tipo},
          onSelectionChanged: (s) {
            setState(() => tipo = s.first);
            _recalc();
          },
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.person),
            title: Text(cliente == null ? 'Seleccionar cliente' : title(cliente!)),
            subtitle: Text(cliente == null
                ? (tipo == '31' ? 'Obligatorio para la 31' : 'Opcional')
                : (pick(cliente, ['rnc'])?.toString() ?? '')),
            trailing: cliente == null
                ? const Icon(Icons.chevron_right)
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      setState(() => cliente = null);
                      _recalc();
                    }),
            onTap: _pickCliente,
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: _addProducto,
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('Producto'))),
          const SizedBox(width: 8),
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: _addLibre,
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Item libre'))),
        ]),
        const SizedBox(height: 8),
        if (lines.isEmpty) const Empty('Agrega productos o items libres.'),
        for (var i = 0; i < lines.length; i++)
          Card(
            child: ListTile(
              title: Text(lines[i].descripcion),
              subtitle: Text(
                  '${money(lines[i].precio)} - ITBIS ${lines[i].tasa.toStringAsFixed(0)}%'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () {
                      setState(() {
                        if (lines[i].cantidad > 1) {
                          lines[i].cantidad--;
                        } else {
                          lines.removeAt(i);
                        }
                      });
                      _recalc();
                    }),
                Text(lines[i].cantidad.toStringAsFixed(0)),
                IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () {
                      setState(() => lines[i].cantidad++);
                      _recalc();
                    }),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        Card(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              _row('Subtotal', money(sub)),
              _row('ITBIS', money(itbis)),
              const Divider(),
              _row('Total', money(total), bold: true),
              if (calculating)
                const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator()),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        BusyButton('Emitir factura', _emit, icon: Icons.send),
      ]),
    );
  }

  Widget _row(String a, String b, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(a, style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
          Text(b, style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
        ]),
      );
}

class _Picker extends StatefulWidget {
  final String path;
  final String label;
  const _Picker({required this.path, required this.label});
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;
  String q = '';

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
      items = await Api.i.list(widget.path);
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final f = items
        .where((m) => q.isEmpty || m.values.any((v) => v.toString().toLowerCase().contains(q.toLowerCase())))
        .toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                  decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Buscar ${widget.label.toLowerCase()}'),
                  onChanged: (v) => setState(() => q = v)),
            ),
            Expanded(
              child: loading
                  ? const Loading()
                  : error != null
                      ? ErrorView(error!, _load)
                      : f.isEmpty
                          ? Empty('No hay ${widget.label.toLowerCase()}s. Crea uno en Catalogo.')
                          : ListView.builder(
                              itemCount: f.length,
                              itemBuilder: (_, i) => ListTile(
                                title: Text(title(f[i])),
                                subtitle: Text((pick(f[i], ['rnc', 'precio']) ?? '').toString()),
                                onTap: () => Navigator.pop(context, f[i]),
                              ),
                            ),
            ),
          ]),
        ),
      ),
    );
  }
}
