// Rainer Cruz - matricula 2025-0061
// Modulo I: registro, login, recuperar clave, cambiar clave, cerrar sesion.
import 'package:flutter/material.dart';
import '../api.dart';
import '../fields.dart';
import '../util.dart';
import '../widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  bool _hide = true;

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    try {
      final r = await Api.i.post('/auth/login', {
        F.loginCorreo: _correo.text.trim(),
        F.loginClave: _clave.text,
      });
      final token = r['token']?.toString();
      if (token == null || token.isEmpty) {
        throw ApiException('El servidor no devolvio token.');
      }
      await Api.i.saveToken(token);
      if (r['usuario'] is Map) Api.i.user = Map<String, dynamic>.from(r['usuario']);

      // Clave temporal: obligar a cambiarla.
      final flagged = await Api.i.readFlag('must_change');
      final serverFlag = deepPick(r, F.mustChangeKeys);
      final must = serverFlag == true ||
          serverFlag?.toString() == '1' ||
          flagged == _correo.text.trim().toLowerCase();
      if (!mounted) return;
      if (must) {
        Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => const ChangePasswordScreen(forced: true)));
      } else {
        Navigator.pushReplacementNamed(context, '/home');
      }
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(children: [
                Icon(Icons.receipt_long,
                    size: 72, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 8),
                Text('Facturacion e-CF',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _correo,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Correo'),
                  validator: validEmail,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _clave,
                  obscureText: _hide,
                  decoration: InputDecoration(
                    labelText: 'Clave',
                    suffixIcon: IconButton(
                        icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _hide = !_hide)),
                  ),
                  validator: (v) => (v == null || v.isEmpty) ? 'Obligatorio' : null,
                ),
                const SizedBox(height: 16),
                BusyButton('Entrar', _login),
                TextButton(
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const ResetScreen())),
                    child: const Text('Olvide mi clave')),
                TextButton(
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const RegisterScreen())),
                    child: const Text('Crear cuenta')),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _apellido = TextEditingController();
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  final _clave2 = TextEditingController();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    try {
      await Api.i.post('/usuarios', {
        F.regNombre: _nombre.text.trim(),
        F.regApellido: _apellido.text.trim(),
        F.regCorreo: _correo.text.trim(),
        F.regClave: _clave.text,
      });
      if (!mounted) return;
      toast('Cuenta creada. Ya puedes iniciar sesion.');
      Navigator.pop(context);
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
              controller: _nombre,
              decoration: const InputDecoration(labelText: 'Nombre'),
              validator: notEmpty),
          const SizedBox(height: 12),
          TextFormField(
              controller: _apellido,
              decoration: const InputDecoration(labelText: 'Apellido'),
              validator: notEmpty),
          const SizedBox(height: 12),
          TextFormField(
              controller: _correo,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Correo'),
              validator: validEmail),
          const SizedBox(height: 12),
          TextFormField(
              controller: _clave,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Clave (min. 8)'),
              validator: validPass),
          const SizedBox(height: 12),
          TextFormField(
              controller: _clave2,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Repetir clave'),
              validator: (v) => v != _clave.text ? 'No coincide' : null),
          const SizedBox(height: 16),
          BusyButton('Registrarme', _save),
        ]),
      ),
    );
  }
}

class ResetScreen extends StatefulWidget {
  const ResetScreen({super.key});
  @override
  State<ResetScreen> createState() => _ResetScreenState();
}

class _ResetScreenState extends State<ResetScreen> {
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();

  Future<void> _reset() async {
    if (!_form.currentState!.validate()) return;
    try {
      final r = await Api.i.post('/auth/reset', {F.resetCorreo: _correo.text.trim()});
      final temp = deepPick(r, F.tempKeys);
      await Api.i.writeFlag('must_change', _correo.text.trim().toLowerCase());
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Clave temporal'),
          content: SelectableText(temp != null
              ? 'Tu clave temporal es:\n\n$temp\n\nAl entrar tendras que cambiarla.'
              : (r['mensaje'] ?? r['message'] ?? 'Solicitud enviada.').toString()),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context), child: const Text('Entendido'))
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar clave')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Escribe tu correo y te mostraremos una clave temporal.'),
          const SizedBox(height: 12),
          TextFormField(
              controller: _correo,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Correo'),
              validator: validEmail),
          const SizedBox(height: 16),
          BusyButton('Obtener clave temporal', _reset),
        ]),
      ),
    );
  }
}

class ChangePasswordScreen extends StatefulWidget {
  final bool forced;
  const ChangePasswordScreen({super.key, this.forced = false});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _nueva2 = TextEditingController();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    try {
      await Api.i.post('/auth/cambiar-clave', {
        F.cambiarActual: _actual.text,
        F.cambiarNueva: _nueva.text,
      });
      await Api.i.writeFlag('must_change', null);
      if (!mounted) return;
      toast('Clave actualizada.');
      if (widget.forced) {
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.forced,
      child: Scaffold(
        appBar: AppBar(
            title: Text(widget.forced ? 'Cambia tu clave temporal' : 'Cambiar clave'),
            automaticallyImplyLeading: !widget.forced),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (widget.forced)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Entraste con una clave temporal. Debes cambiarla para continuar.'),
              ),
            TextFormField(
                controller: _actual,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Clave actual'),
                validator: (v) => (v == null || v.isEmpty) ? 'Obligatorio' : null),
            const SizedBox(height: 12),
            TextFormField(
                controller: _nueva,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Clave nueva (min. 8)'),
                validator: validPass),
            const SizedBox(height: 12),
            TextFormField(
                controller: _nueva2,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Repetir clave nueva'),
                validator: (v) => v != _nueva.text ? 'No coincide' : null),
            const SizedBox(height: 16),
            BusyButton('Guardar', _save),
          ]),
        ),
      ),
    );
  }
}
