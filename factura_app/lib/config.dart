// Rainer Cruz - matricula 2025-0061 - Proyecto Final ITLA
// Configuracion central. La matricula es la del capitan (no la demo 99999999).

const String kBaseUrl = 'https://factura.ia3x.com/apix';
const String kHost = 'https://factura.ia3x.com';

/// Matricula del capitan, tal como la espera el API en el header Authorization.
/// Si el API la espera con guion (2025-0061), cambiala aqui.
const String kMatricula = '20250061';

/// Cantidad de registros por pagina en listados.
const int kPageSize = 20;
