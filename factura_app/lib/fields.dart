// Rainer Cruz - matricula 2025-0061
// Nombres de campos y rutas que NO estaban confirmados en el mandato.
// Si el Swagger usa otros nombres, se corrigen aqui y en ningun otro lugar.

class F {
  // Registro / login
  static const regNombre = 'nombre';
  static const regApellido = 'apellido';
  static const regCorreo = 'correo';
  static const regClave = 'clave';
  static const loginCorreo = 'correo';
  static const loginClave = 'clave';
  static const resetCorreo = 'correo';
  static const cambiarActual = 'clave_actual';
  static const cambiarNueva = 'clave_nueva';

  // Claves posibles donde el API devuelve la clave temporal
  static const tempKeys = ['clave_temporal', 'clave_temp', 'temporal', 'clave', 'password'];
  // Claves posibles que indican "debe cambiar la clave"
  static const mustChangeKeys = ['debe_cambiar_clave', 'cambiar_clave', 'must_change', 'clave_temporal_activa'];

  // Rutas no confirmadas
  static const pathRespuestas = '/foro/preguntas/{id}/respuestas';
  static const pathPregunta = '/foro/preguntas/{id}';
  static const verificarParam = 'codigo';
  static const searchParams = ['q', 'buscar'];
  static const pageParam = 'pagina';
  static const limitParam = 'limite';
}

class FieldDef {
  final String key;
  final String label;
  final bool required;
  final bool number;
  final bool email;
  final bool phone;
  final bool rnc;
  final String? initial;
  const FieldDef(this.key, this.label,
      {this.required = false,
      this.number = false,
      this.email = false,
      this.phone = false,
      this.rnc = false,
      this.initial});
}

const clienteFields = <FieldDef>[
  FieldDef('rnc', 'RNC / Cedula', rnc: true),
  FieldDef('nombre', 'Nombre o razon social', required: true),
  FieldDef('correo', 'Correo', email: true),
  FieldDef('telefono', 'Telefono', phone: true),
  FieldDef('direccion', 'Direccion'),
];

const productoFields = <FieldDef>[
  FieldDef('nombre', 'Nombre', required: true),
  FieldDef('precio', 'Precio unitario', required: true, number: true),
  FieldDef('tasa_itbis', 'Tasa ITBIS (%)', required: true, number: true, initial: '18'),
  FieldDef('descripcion', 'Descripcion'),
];
