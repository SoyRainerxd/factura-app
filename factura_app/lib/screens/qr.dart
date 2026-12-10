// Rainer Cruz - matricula 2025-0061
// Modulo VI: verificar factura por QR.
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../api.dart';
import '../fields.dart';
import '../widgets.dart';

class QrScreen extends StatefulWidget {
  const QrScreen({super.key});
  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  final _manual = TextEditingController();
  bool _busy = false;

  Future<void> _verify(String code) async {
    if (_busy || code.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final r = await Api.i.get('/facturas/verificar', query: {F.verificarParam: code.trim()});
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Resultado'),
          content: SingleChildScrollView(child: SelectableText(r.toString())),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))
          ],
        ),
      );
    } catch (e) {
      showError(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verificar por QR')),
      body: Column(children: [
        Expanded(
          child: MobileScanner(
            onDetect: (capture) {
              final v = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
              if (v != null) _verify(v);
            },
            errorBuilder: (c, e, w) => const Empty('No se pudo abrir la camara. Revisa el permiso.'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
                child: TextField(
                    controller: _manual,
                    decoration: const InputDecoration(labelText: 'O escribe el codigo'))),
            const SizedBox(width: 8),
            FilledButton(
                onPressed: _busy ? null : () => _verify(_manual.text),
                child: const Text('Verificar')),
          ]),
        ),
      ]),
    );
  }
}
