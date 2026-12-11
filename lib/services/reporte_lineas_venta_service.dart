import 'package:dio/dio.dart';
import '../models/reporte_linea_venta.dart';

class ReporteLineasVentaResponse {
  final List<ReporteLineaVenta> data;
  final int page;
  final int pageSize;
  final int totalOrdenes;
  final int totalPages;
  final int returned;
  final double elapsed;

  ReporteLineasVentaResponse({
    required this.data,
    required this.page,
    required this.pageSize,
    required this.totalOrdenes,
    required this.totalPages,
    required this.returned,
    required this.elapsed,
  });
}

class ReporteLineasVentaService {
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 300),
    ),
  );

  Future<ReporteLineasVentaResponse> buscar({
    required String token,
    required String fechaInicio,
    required String fechaFin,
    required int page,
    int pageSize = 100,
  }) async {
    final response = await _dio.get(
      'https://portal.luvegi.com/api_luvegi/reporte_lineas_venta.php',
      queryParameters: {
        'fecha_inicio': fechaInicio,
        'fecha_fin': fechaFin,
        'page': page,
        'page_size': pageSize,
      },
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ),
    );

    final json = response.data;

    if (json is! Map) {
      final recibido = json == null
          ? 'El servidor devolvió una respuesta vacía al generar el reporte.'
          : 'Respuesta inesperada del servidor (${response.statusCode}).';
      throw Exception(recibido);
    }

    if (json['ok'] != true) {
      throw Exception(
        (json['mensaje'] ?? json['error'] ?? 'Error al obtener reporte.')
            .toString(),
      );
    }

    final rows = (json['data'] as List? ?? const [])
        .map((e) => ReporteLineaVenta.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return ReporteLineasVentaResponse(
      data: rows,
      page: int.tryParse('${json['page'] ?? page}') ?? page,
      pageSize: int.tryParse('${json['page_size'] ?? pageSize}') ?? pageSize,
      totalOrdenes: int.tryParse('${json['total_ordenes'] ?? 0}') ?? 0,
      totalPages: int.tryParse('${json['total_pages'] ?? 0}') ?? 0,
      returned: int.tryParse('${json['returned'] ?? 0}') ?? 0,
      elapsed: double.tryParse('${json['elapsed'] ?? 0}') ?? 0,
    );
  }

  Future<List<int>> descargarCsv({
    required String token,
    required String fechaInicio,
    required String fechaFin,
    required bool pendientesEntrega,
  }) async {
    final response = await _dio.get(
      'https://portal.luvegi.com/api_luvegi/exportar_reporte_lineas_venta.php',
      queryParameters: {
        'fecha_inicio': fechaInicio,
        'fecha_fin': fechaFin,
        'pendientes_entrega': pendientesEntrega ? '1' : '0',
      },
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'text/csv',
        },
        responseType: ResponseType.bytes,
      ),
    );

    final bytes = response.data;
    if (bytes is! List<int> || bytes.isEmpty) {
      throw Exception('No se pudo descargar el reporte.');
    }
    return bytes;
  }
}
