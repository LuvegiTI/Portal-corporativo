import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class MisOtRentaService {
  static const String _baseUrl = 'https://portal.luvegi.com/api_luvegi/mis_ot_renta.php';

  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<List<dynamic>> listar() async {
    final uri = Uri.parse(_baseUrl).replace(queryParameters: {'accion': 'listar'});
    final resp = await http.get(uri, headers: await _headers());
    final body = resp.body.trim();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final snippet = body.isEmpty ? '(vacío)' : (body.length > 200 ? '${body.substring(0, 200)}…' : body);
      throw Exception('Error del servidor (${resp.statusCode}). $snippet');
    }
    if (body.isEmpty) {
      throw Exception('Respuesta vacía del servidor.');
    }
    Map<String, dynamic> data;
    try {
      data = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Respuesta inválida del servidor (no es JSON).');
    }
    if (data['ok'] == true && data['data'] is List) {
      return data['data'] as List<dynamic>;
    }
    throw Exception((data['error'] ?? data['mensaje'] ?? 'Error al listar OT').toString());
  }

  Future<Map<String, dynamic>> detalle(int otId) async {
    final uri = Uri.parse(_baseUrl).replace(queryParameters: {'accion': 'detalle'});
    final resp = await http.post(
      uri,
      headers: await _headers(),
      body: jsonEncode({'ot_id': otId}),
    );
    final body = resp.body.trim();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final snippet = body.isEmpty ? '(vacío)' : (body.length > 200 ? '${body.substring(0, 200)}…' : body);
      throw Exception('Error del servidor (${resp.statusCode}). $snippet');
    }
    if (body.isEmpty) {
      throw Exception('Respuesta vacía del servidor.');
    }
    Map<String, dynamic> data;
    try {
      data = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Respuesta inválida del servidor (no es JSON).');
    }
    if (data['ok'] == true && data['data'] is Map) {
      return data['data'] as Map<String, dynamic>;
    }
    throw Exception((data['error'] ?? data['mensaje'] ?? 'Error al obtener detalle').toString());
  }

  Future<void> guardar(int otId, Map<String, dynamic> campos) async {
    final uri = Uri.parse(_baseUrl).replace(queryParameters: {'accion': 'guardar'});
    final bodyReq = {'ot_id': otId, ...campos};
    final resp = await http.post(
      uri,
      headers: await _headers(),
      body: jsonEncode(bodyReq),
    );
    final body = resp.body.trim();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final snippet = body.isEmpty ? '(vacío)' : (body.length > 200 ? '${body.substring(0, 200)}…' : body);
      throw Exception('Error del servidor (${resp.statusCode}). $snippet');
    }
    if (body.isEmpty) {
      throw Exception('Respuesta vacía del servidor.');
    }
    Map<String, dynamic> data;
    try {
      data = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Respuesta inválida del servidor (no es JSON).');
    }
    if (data['ok'] == true) return;
    throw Exception((data['mensaje'] ?? data['error'] ?? 'Error al guardar').toString());
  }

  Future<void> finalizar(int otId, Map<String, dynamic> campos) async {
    final uri = Uri.parse(_baseUrl).replace(queryParameters: {'accion': 'finalizar'});
    final bodyReq = {'ot_id': otId, ...campos};
    final resp = await http.post(
      uri,
      headers: await _headers(),
      body: jsonEncode(bodyReq),
    );
    final body = resp.body.trim();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final snippet = body.isEmpty ? '(vacío)' : (body.length > 200 ? '${body.substring(0, 200)}…' : body);
      throw Exception('Error del servidor (${resp.statusCode}). $snippet');
    }
    if (body.isEmpty) {
      throw Exception('Respuesta vacía del servidor.');
    }
    Map<String, dynamic> data;
    try {
      data = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Respuesta inválida del servidor (no es JSON).');
    }
    if (data['ok'] == true) return;
    throw Exception((data['mensaje'] ?? data['error'] ?? 'Error al finalizar').toString());
  }
}
