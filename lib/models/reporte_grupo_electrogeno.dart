class IngresoProgramado {
  final String oc;
  final String referencia;
  final DateTime? fecha;
  final String estado;
  final double cantidad;

  IngresoProgramado({
    required this.oc,
    required this.referencia,
    required this.estado,
    this.fecha,
    this.cantidad = 0,
  });

  factory IngresoProgramado.fromJson(Map<String, dynamic> json) {
    return IngresoProgramado(
      oc: (json['oc'] ?? '').toString(),
      referencia: (json['referencia'] ?? '').toString(),
      estado: (json['estado'] ?? '').toString(),
      fecha: _parseFecha(json['fecha']),
      cantidad: double.tryParse('${json['cantidad']}') ?? 0.0,
    );
  }
}

class ReporteGrupoElectrogeno {
  final String categoria;
  final String producto;
  final double aLaMano;
  final double entrante;
  final double saliente;
  final double disponible;
  final String listaPrecios;
  final double precioFijo;
  final bool tieneRegla;
  final DateTime? fechaProgramada;
  final List<IngresoProgramado> fechasProgramadas;

  ReporteGrupoElectrogeno({
    required this.categoria,
    required this.producto,
    required this.aLaMano,
    required this.entrante,
    required this.saliente,
    required this.disponible,
    required this.listaPrecios,
    required this.precioFijo,
    required this.tieneRegla,
    this.fechaProgramada,
    this.fechasProgramadas = const [],
  });

  factory ReporteGrupoElectrogeno.fromJson(Map<String, dynamic> json) {
    final fechas = (json['fechas_programadas'] as List?)
            ?.whereType<Map>()
            .map((item) => IngresoProgramado.fromJson(Map<String, dynamic>.from(item)))
            .toList() ??
        const <IngresoProgramado>[];

    return ReporteGrupoElectrogeno(
      categoria: (json['categoria'] ?? '').toString(),
      producto: (json['producto'] ?? '').toString(),
      aLaMano: double.tryParse('${json['a_la_mano']}') ?? 0.0,
      entrante: double.tryParse('${json['entrante']}') ?? 0.0,
      saliente: double.tryParse('${json['saliente']}') ?? 0.0,
      disponible: double.tryParse('${json['disponible']}') ?? 0.0,
      listaPrecios: (json['lista_precios'] ?? '').toString(),
      precioFijo: double.tryParse('${json['precio_fijo']}') ?? 0.0,
      tieneRegla: json['tiene_regla'] == true,
      fechaProgramada: _parseFecha(json['fecha_programada']) ??
          (fechas.isNotEmpty ? fechas.first.fecha : null),
      fechasProgramadas: fechas,
    );
  }
}

DateTime? _parseFecha(dynamic valor) {
  final texto = (valor ?? '').toString().trim();
  if (texto.isEmpty) return null;
  final parsed = DateTime.tryParse(texto);
  if (parsed == null) return null;
  if (parsed.isUtc) return parsed.toLocal();
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
  ).toLocal();
}
