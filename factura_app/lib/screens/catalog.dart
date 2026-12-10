// Rainer Cruz - matricula 2025-0061
// Modulo II: clientes y productos (listar con busqueda, crear, editar, eliminar, RNC).
import 'package:flutter/material.dart';
import '../api.dart';
import '../fields.dart';
import '../util.dart';
import '../widgets.dart';

class CatalogPage extends StatelessWidget {
  const CatalogPage({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Catalogo'),
          bottom: const TabBar(tabs: [Tab(text: 'Clientes'), Tab(text: 'Productos')]),
        ),
        body: const TabBarView(children: [
          CrudList(path: '/clientes', singular: 'cliente', fields: clienteFields),
          CrudList(path: '/productos', singular: 'producto', fields: productoFields),
        ]),
      ),
    );
  }
}

class CrudList extends StatefulWidget {
  final String path;
  final String singular;
  final List<FieldDef> fields;
  const CrudList(
      {super.key, required this.path, required this.singular, required this.fields});
  @override
  State<CrudList> createState() => _CrudListState();
}

class _CrudListState extends State<CrudList> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;
  String query = '';

  @override
  bool get wantKeepAlive => true;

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
      items = await Api.i.list(widget.path, query: {
        for (final p in F.searchParams) if (query.isNotEmpty) p: query,
      });
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  List<Map<String, dynamic>> get _filtered {
    if (query.isEmpty) return items;
    final q = query.toLowerCase();
    return items.where((m) => m.values.any((v) => v.toString().toLowerCase().contains(q))).toList();
  }

  Future<void> _edit([Map<String, dynamic>? item]) async {
    final ok = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => EntityForm(
                path: widget.path,
                singular: widget.singular,
                fields: widget.fields,
                item: item)));
    if (ok == true) _load();
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    if (!await confirm(context, 'Eliminar ${widget.singular} "${title(item)}"?')) return;
    try {
      await Api.i.delete('${widget.path}/${item['id']}');
      toast('Eliminado');
      _load();
    } catch (e) {
      showError(e);
    }
  }

  String _subtitle(Map<String, dynamic> m) {
    final parts = <String>[];
    for (final f in widget.fields) {
      if (f.key == 'nombre') continue;
      final v = m[f.key];
      if (v != null && v.toString().isNotEmpty) {
        parts.add(f.number && f.key == 'precio' ? money(v) : '${f.label}: $v');
      }
    }
    return parts.join(' - ');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      floatingActionButton: FloatingActionButton(
          heroTag: widget.path, onPressed: () => _edit(), child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), hintText: 'Buscar'),
            onChanged: (v) => setState(() => query = v.trim()),
            onSubmitted: (_) => _load(),
          ),
        ),
        Expanded(
          child: loading
              ? const Loading()
              : error != null
                  ? ErrorView(error!, _load)
                  : _filtered.isEmpty
                      ? Empty('No hay ${widget.singular}s.')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                            itemCount: _filtered.length,
                            itemBuilder: (_, i) {
                              final m = _filtered[i];
                              return Card(
                                child: ListTile(
                                  title: Text(title(m)),
                                  subtitle: Text(_subtitle(m)),
                                  onTap: () => _edit(m),
                                  trailing: IconButton(
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () => _delete(m)),
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}

class EntityForm extends StatefulWidget {
  final String path;
  final String singular;
  final List<FieldDef> fields;
  final Map<String, dynamic>? item;
  const EntityForm(
      {super.key,
      required this.path,
      required this.singular,
      required this.fields,
      this.item});
  @override
  State<EntityForm> createState() => _EntityFormState();
}

class _EntityFormState extends State<EntityForm> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c = {
    for (final f in widget.fields)
      f.key: TextEditingController(
          text: widget.item?[f.key]?.toString() ?? f.initial ?? '')
  };
  bool _lookingUp = false;

  Future<void> _rncLookup(FieldDef f) async {
    final rnc = _c[f.key]!.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (rnc.length != 9 && rnc.length != 11) {
      toast('El RNC tiene 9 digitos y la cedula 11.');
      return;
    }
    setState(() => _lookingUp = true);
    try {
      final r = await Api.i.get('/rnc/$rnc');
      final nombre = deepPick(r, ['nombre', 'razon_social', 'nombre_comercial']);
      if (nombre != null && _c.containsKey('nombre')) {
        _c['nombre']!.text = nombre.toString();
        toast('Encontrado en la DGII');
      } else {
        toast('RNC consultado, sin nombre en la respuesta.');
      }
    } catch (e) {
      showError(e);
    }
    if (mounted) setState(() => _lookingUp = false);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final body = <String, dynamic>{};
    for (final f in widget.fields) {
      final t = _c[f.key]!.text.trim();
      if (t.isEmpty) continue;
      body[f.key] = f.number ? toNum(t) : t;
    }
    try {
      if (widget.item == null) {
        await Api.i.post(widget.path, body);
      } else {
        await Api.i.put('${widget.path}/${widget.item!['id']}', body);
      }
      if (!mounted) return;
      toast('Guardado');
      Navigator.pop(context, true);
    } catch (e) {
      showError(e);
    }
  }

  String? _validate(FieldDef f, String? v) {
    final t = v?.trim() ?? '';
    if (f.required && t.isEmpty) return 'Obligatorio';
    if (t.isEmpty) return null;
    if (f.email) return validEmail(t);
    if (f.number && double.tryParse(t) == null) return 'Numero invalido';
    if (f.rnc) {
      final d = t.replaceAll(RegExp(r'[^0-9]'), '');
      if (d.length != 9 && d.length != 11) return 'RNC (9) o cedula (11 digitos)';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text('${widget.item == null ? 'Nuevo' : 'Editar'} ${widget.singular}')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          for (final f in widget.fields) ...[
            TextFormField(
              controller: _c[f.key],
              keyboardType: f.number
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : f.email
                      ? TextInputType.emailAddress
                      : (f.phone || f.rnc)
                          ? TextInputType.phone
                          : TextInputType.text,
              decoration: InputDecoration(
                labelText: f.label,
                suffixIcon: f.rnc
                    ? (_lookingUp
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2)))
                        : IconButton(
                            icon: const Icon(Icons.search),
                            tooltip: 'Consultar en la DGII',
                            onPressed: () => _rncLookup(f)))
                    : null,
              ),
              validator: (v) => _validate(f, v),
            ),
            const SizedBox(height: 12),
          ],
          BusyButton('Guardar', _save),
        ]),
      ),
    );
  }
}
