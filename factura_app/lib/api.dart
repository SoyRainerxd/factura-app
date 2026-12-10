// Rainer Cruz - matricula 2025-0061
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'config.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> msgKey = GlobalKey<ScaffoldMessengerState>();

class ApiException implements Exception {
  final String message;
  final String? codigo;
  final int? status;
  final int? retryIn;
  ApiException(this.message, {this.codigo, this.status, this.retryIn});
  @override
  String toString() => message;
}

class Api {
  Api._() {
    dio = Dio(BaseOptions(
      baseUrl: kBaseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 45),
      headers: {'Accept': 'application/json'},
      validateStatus: (_) => true,
    ));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) {
        // Antes del login: matricula. Despues: token (sin "Bearer").
        o.headers['Authorization'] = _token ?? kMatricula;
        h.next(o);
      },
    ));
  }
  static final Api i = Api._();

  late final Dio dio;
  final _store = const FlutterSecureStorage();
  String? _token;
  Map<String, dynamic>? user;

  bool get logged => _token != null;
  String? get token => _token;

  Future<void> load() async {
    try {
      _token = await _store.read(key: 'token');
    } catch (_) {
      _token = null;
    }
  }

  Future<void> saveToken(String t) async {
    _token = t;
    await _store.write(key: 'token', value: t);
  }

  Future<void> clear() async {
    _token = null;
    user = null;
    try {
      await _store.delete(key: 'token');
    } catch (_) {}
  }

  Future<String?> readFlag(String k) => _store.read(key: k);
  Future<void> writeFlag(String k, String? v) async {
    if (v == null) {
      await _store.delete(key: k);
    } else {
      await _store.write(key: k, value: v);
    }
  }

  /// 401 con sesion activa: limpiar y volver al login.
  Future<void> _expire() async {
    await clear();
    msgKey.currentState?.showSnackBar(
        const SnackBar(content: Text('Tu sesion expiro. Inicia sesion de nuevo.')));
    navKey.currentState?.pushNamedAndRemoveUntil('/login', (_) => false);
  }

  // El API pide enteros (ej. tasa_itbis: 18), no 18.0: se convierten los decimales exactos.
  dynamic _clean(dynamic v) {
    if (v is double && v == v.truncateToDouble() && v.abs() < 1e12) return v.toInt();
    if (v is Map) return v.map((k, e) => MapEntry(k, _clean(e)));
    if (v is List) return v.map(_clean).toList();
    return v;
  }

  Future<Map<String, dynamic>> _req(String method, String path,
      {Object? data, Map<String, dynamic>? query}) async {
    final hadSession = _token != null;
    try {
      final r = await dio.request(path,
          data: data is FormData ? data : _clean(data),
          queryParameters: query,
          options: Options(method: method));
      final status = r.statusCode ?? 0;
      final body = r.data;
      final map = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
      if (status == 401 && hadSession) {
        await _expire();
        throw ApiException('Sesion expirada', status: 401);
      }
      if (status == 429) {
        final s = int.tryParse('${map['reintentar_en'] ?? ''}');
        throw ApiException(
            map['error']?.toString() ??
                'Demasiadas solicitudes. Espera${s != null ? ' $s s' : ' un momento'}.',
            status: 429,
            retryIn: s);
      }
      if (status >= 400 || map['ok'] == false) {
        throw ApiException(
            (map['error'] ?? map['mensaje'] ?? 'Error $status').toString(),
            codigo: map['codigo']?.toString(),
            status: status);
      }
      if (body is List) return {'ok': true, 'datos': body};
      return map;
    } on DioException catch (e) {
      throw ApiException(_dioMessage(e));
    }
  }

  String _dioMessage(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'Tiempo de espera agotado. Intenta de nuevo.';
      case DioExceptionType.connectionError:
        return 'Sin conexion con el servidor.';
      default:
        return 'Error de red: ${e.message ?? 'desconocido'}';
    }
  }

  Future<Map<String, dynamic>> get(String p, {Map<String, dynamic>? query}) =>
      _req('GET', p, query: query);
  Future<Map<String, dynamic>> post(String p, [Object? data]) =>
      _req('POST', p, data: data);
  Future<Map<String, dynamic>> put(String p, [Object? data]) =>
      _req('PUT', p, data: data);
  Future<Map<String, dynamic>> delete(String p) => _req('DELETE', p);

  Future<Map<String, dynamic>> upload(String p, String field, String filePath,
      {Map<String, dynamic>? extra}) async {
    final form = FormData.fromMap({
      ...?extra,
      field: await MultipartFile.fromFile(filePath,
          filename: filePath.split('/').last),
    });
    return _req('POST', p, data: form);
  }

  /// Descarga el PDF (requiere header Authorization) y lo abre.
  Future<void> openPdf(String id) async {
    try {
      final r = await dio.get<List<int>>('/facturas/$id/pdf',
          options: Options(responseType: ResponseType.bytes));
      if ((r.statusCode ?? 0) == 401) {
        await _expire();
        throw ApiException('Sesion expirada', status: 401);
      }
      if ((r.statusCode ?? 0) >= 400) {
        throw ApiException('No se pudo obtener el PDF (${r.statusCode})');
      }
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/factura_$id.pdf');
      await f.writeAsBytes(r.data ?? []);
      final res = await OpenFilex.open(f.path);
      if (res.type != ResultType.done) {
        throw ApiException('No hay visor de PDF instalado en el telefono.');
      }
    } on DioException catch (e) {
      throw ApiException(_dioMessage(e));
    }
  }

  Future<List<Map<String, dynamic>>> list(String path,
      {Map<String, dynamic>? query}) async {
    final r = await get(path, query: query);
    return _asList(r);
  }

  List<Map<String, dynamic>> _asList(Map<String, dynamic> resp) {
    dynamic list;
    for (final k in ['datos', 'items', 'data', 'resultados', 'lista']) {
      if (resp[k] is List) {
        list = resp[k];
        break;
      }
    }
    list ??= resp.values.firstWhere((v) => v is List, orElse: () => <dynamic>[]);
    return (list as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}
