import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier, kIsWeb;
import 'package:flutter/material.dart';
import 'package:data_table_2/data_table_2.dart';
import 'package:excel/excel.dart' as excel_lib;
import 'package:file_saver/file_saver.dart';
import 'package:intl/intl.dart';

import '../design_system/luvegi_button.dart';
import '../design_system/luvegi_card.dart';
import '../design_system/luvegi_loading.dart';
import '../design_system/luvegi_report_viewport.dart';
import '../design_system/luvegi_text_field.dart';
import '../models/reporte_grupo_electrogeno.dart';
import '../services/reporte_grupos_electrogenos_service.dart';
import '../theme/luvegi_colors.dart';
import '../theme/luvegi_radius.dart';
import '../theme/luvegi_spacing.dart';
import '../theme/luvegi_text.dart';
import '../utils/mensaje_error.dart';

class ReporteGruposElectrogenosPage extends StatefulWidget {
  final String token;
  final List<String> permisos;
  final String? rol;

  const ReporteGruposElectrogenosPage({
    super.key,
    required this.token,
    required this.permisos,
    this.rol,
  });

  @override
  State<ReporteGruposElectrogenosPage> createState() =>
      _ReporteGruposElectrogenosPageState();
}

class _ReporteGruposElectrogenosPageState
    extends State<ReporteGruposElectrogenosPage>
    with LuvegiProgresoMixin {
  final _service = ReporteGruposElectrogenosService();
  final _categoriaCtrl = TextEditingController(text: '01-GRUPOS ELECTROGEN');
  final _productoCtrl = TextEditingController();
  final ValueNotifier<String> _filtroProducto = ValueNotifier<String>('');
  final DateFormat _formatoFecha = DateFormat('dd/MM/yyyy HH:mm');
  static const int _tamanoPagina = 50;

  bool cargando = false;
  int _pagina = 0;
  bool exportando = false;
  String? error;
  List<ReporteGrupoElectrogeno> filas = [];
  String categoriaConsultada = '';
  OverlayEntry? _overlayFechas;

  bool get _esAdmin {
    final r = (widget.rol ?? '').trim().toUpperCase();
    return r == 'ADMIN' || r == 'ADMINISTRADOR';
  }

  bool get puedeConsultar =>
      _esAdmin ||
      widget.permisos.any(
        (p) => p.trim().toUpperCase() == 'REPORTE_GRUPOS_ELECTROGENOS',
      );

  bool get puedeExportar =>
      _esAdmin ||
      widget.permisos.any((p) => p.trim().toUpperCase() == 'EXPORTAR_EXCEL');

  List<ReporteGrupoElectrogeno> get _filasFiltradas {
    final filtro = _filtroProducto.value;
    if (filtro.isEmpty) return filas;
    return filas
        .where((r) => r.producto.toLowerCase().contains(filtro))
        .toList();
  }

  int get _totalPaginas {
    final total = _filasFiltradas.length;
    return total == 0 ? 1 : (total / _tamanoPagina).ceil();
  }

  List<ReporteGrupoElectrogeno> get _filasVisibles {
    final inicio = _pagina * _tamanoPagina;
    if (inicio >= _filasFiltradas.length) return [];
    final fin = (inicio + _tamanoPagina).clamp(0, _filasFiltradas.length);
    return _filasFiltradas.sublist(inicio, fin);
  }

  @override
  void dispose() {
    cancelarProgresoTimer();
    _cerrarFechas();
    _categoriaCtrl.dispose();
    _productoCtrl.dispose();
    _filtroProducto.dispose();
    super.dispose();
  }

  Future<void> buscar() async {
    FocusScope.of(context).unfocus();
    final categoria = _categoriaCtrl.text.trim();

    if (!puedeConsultar) {
      setState(() => error = 'No tienes permiso para consultar este reporte.');
      return;
    }

    setState(() {
      cargando = true;
      error = null;
      filas = [];
    });

    iniciarProgreso();

    try {
      final res = await _service.consultar(
        token: widget.token,
        categoria: categoria,
      );

      if (!mounted) return;
      setState(() {
        filas = res.data.where((r) => r.precioFijo > 0).toList();
        categoriaConsultada = res.categoria;
        _pagina = 0;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString().replaceFirst('Exception: ', '');
        filas = [];
      });
    } finally {
      if (mounted) {
        detenerProgreso();
        setState(() => cargando = false);
      }
    }
  }

  Future<void> exportarExcel() async {
    if (exportando) return;

    if (!puedeExportar) {
      setState(() => error = 'No tienes permiso para exportar a Excel.');
      return;
    }

    if (filas.isEmpty) {
      setState(() => error = 'Consulta el reporte antes de exportar.');
      return;
    }
    if (_filasFiltradas.isEmpty) {
      setState(() => error = 'No hay productos que coincidan con el filtro.');
      return;
    }

    setState(() => exportando = true);
    iniciarProgreso(
      titulo: 'Generando Excel',
      pasos: const [
        'Preparando la exportación',
        'Reuniendo los productos',
        'Creando el archivo Excel',
        'Guardando el archivo',
      ],
    );
    try {
      final excel = excel_lib.Excel.createExcel();
      final sheet = excel['Lista de Precios'];
      excel.delete('Sheet1');

      sheet.appendRow([
        excel_lib.TextCellValue('Categoría'),
        excel_lib.TextCellValue('Producto'),
        excel_lib.TextCellValue('A la mano'),
        excel_lib.TextCellValue('Entrante'),
        excel_lib.TextCellValue('Saliente'),
        excel_lib.TextCellValue('Cantidad Disponible'),
        excel_lib.TextCellValue('Precio Fijo'),
        excel_lib.TextCellValue('Fecha Programada'),
        excel_lib.TextCellValue('Lista de Precios'),
      ]);

      for (final r in _filasFiltradas) {
        sheet.appendRow([
          excel_lib.TextCellValue(r.categoria),
          excel_lib.TextCellValue(r.producto),
          excel_lib.TextCellValue(r.aLaMano.toString()),
          excel_lib.TextCellValue(r.entrante.toString()),
          excel_lib.TextCellValue(r.saliente.toString()),
          excel_lib.TextCellValue(r.disponible.toString()),
          excel_lib.TextCellValue(r.precioFijo.toString()),
          excel_lib.TextCellValue(_fechasTexto(r)),
          excel_lib.TextCellValue(r.listaPrecios),
        ]);
      }

      const nombreArchivo = 'Lista_de_Precios.xlsx';
      if (kIsWeb) {
        excel.save(fileName: nombreArchivo);
      } else {
        final fileBytes = excel.save();
        if (fileBytes != null) {
          await FileSaver.instance.saveFile(
            name: nombreArchivo.replaceAll('.xlsx', ''),
            bytes: Uint8List.fromList(fileBytes),
            ext: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(MensajeError.desdeExcepcion(e))));
      }
    } finally {
      detenerProgreso();
      if (mounted) setState(() => exportando = false);
    }
  }

  String _numero(double valor) => valor.toStringAsFixed(2);

  String _cantidad(double valor) {
    if (valor == valor.roundToDouble()) return valor.toInt().toString();
    return valor.toStringAsFixed(2);
  }

  String _fechaProgramada(DateTime? fecha) =>
      fecha == null ? '—' : _formatoFecha.format(fecha);

  String _fechasTexto(ReporteGrupoElectrogeno r) {
    if (r.fechasProgramadas.isEmpty) return _fechaProgramada(r.fechaProgramada);
    return r.fechasProgramadas.map((f) {
      final oc = f.oc.isEmpty
          ? (f.referencia.isEmpty ? 'Sin OC' : f.referencia)
          : f.oc;
      return '$oc: ${_fechaProgramada(f.fecha)} (${_cantidad(f.cantidad)} uds)';
    }).join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final compacto = MediaQuery.sizeOf(context).width < 800;

    if (!puedeConsultar) {
      return Scaffold(
        backgroundColor: LuvegiColors.background,
        body: Center(
          child: Text(
            'No tienes permiso para acceder al reporte.',
            style: LuvegiText.body.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    final contenido = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(esMovil: compacto),
        const SizedBox(height: LuvegiSpacing.lg),
        _filtros(compacto),
        if (error != null) ...[
          const SizedBox(height: LuvegiSpacing.md),
          _errorCard(),
        ],
        if (filas.isNotEmpty) ...[
          const SizedBox(height: LuvegiSpacing.md),
          ValueListenableBuilder<String>(
            valueListenable: _filtroProducto,
            builder: (_, _, _) => _resumen(),
          ),
        ],
        const SizedBox(height: LuvegiSpacing.md),
      ],
    );

    return Scaffold(
      backgroundColor: LuvegiColors.background,
      body: SafeArea(
        child: compacto
            ? SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(LuvegiSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    contenido,
                    SizedBox(
                      height: filas.isEmpty ? 300 : 500,
                      child: ValueListenableBuilder<String>(
                        valueListenable: _filtroProducto,
                        builder: (_, _, _) => _resultados(compacto),
                      ),
                    ),
                    ValueListenableBuilder<String>(
                      valueListenable: _filtroProducto,
                      builder: (_, _, _) => _paginador(),
                    ),
                  ],
                ),
              )
            : LuvegiReportViewport(
                child: Padding(
                padding: const EdgeInsets.all(LuvegiSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    contenido,
                    Expanded(
                      child: ValueListenableBuilder<String>(
                        valueListenable: _filtroProducto,
                        builder: (_, _, _) => _resultados(compacto),
                      ),
                    ),
                    ValueListenableBuilder<String>(
                      valueListenable: _filtroProducto,
                      builder: (_, _, _) => _paginador(),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }

  Widget _header({bool esMovil = false}) {
    return Row(
      children: [
        Container(
          width: esMovil ? 40 : 46,
          height: esMovil ? 40 : 46,
          decoration: BoxDecoration(
            color: LuvegiColors.menuHover,
            borderRadius: BorderRadius.circular(LuvegiRadius.md),
          ),
          child: Icon(
            Icons.bolt_rounded,
            color: LuvegiColors.secondary,
            size: esMovil ? 22 : 24,
          ),
        ),
        const SizedBox(width: LuvegiSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lista de Precios',
                style: LuvegiText.title.copyWith(fontSize: esMovil ? 17 : 20),
              ),
              const SizedBox(height: LuvegiSpacing.xs),
              Text(
                'Stock y listas de precios por categoría de producto.',
                style: LuvegiText.bodySecondary,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filtros(bool compacto) {
    final contenido = Wrap(
      spacing: LuvegiSpacing.md,
      runSpacing: LuvegiSpacing.md,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        LuvegiTextField(
          controller: _categoriaCtrl,
          label: 'Categoría',
          hint: 'Ej. 01-GRUPOS ELECTROGEN',
          prefixIcon: Icons.category_outlined,
          textInputAction: TextInputAction.search,
          width: compacto ? double.infinity : 320,
          onSubmitted: (_) => buscar(),
        ),
        LuvegiTextField(
          controller: _productoCtrl,
          label: 'Producto',
          hint: 'Filtrar por nombre',
          prefixIcon: Icons.inventory_2_outlined,
          textInputAction: TextInputAction.search,
          width: compacto ? double.infinity : 280,
          onChanged: (v) {
            _filtroProducto.value = v.trim().toLowerCase();
            _pagina = 0;
          },
        ),
        LuvegiButton.primary(
          text: cargando ? 'Buscando...' : 'Buscar',
          icon: Icons.search_rounded,
          loading: cargando,
          onPressed: cargando ? null : buscar,
        ),
        
        Visibility(
        visible:false,
        child:LuvegiButton.secondary(
          text: exportando ? 'Exportando...' : 'Exportar Excel',
          icon: exportando ? null : Icons.download_rounded,
          onPressed: cargando || exportando || !puedeExportar
          
              ? null
              : exportarExcel,
        ),
        ),
      ],
    );

    return LuvegiCard(
      padding: const EdgeInsets.all(LuvegiSpacing.lg),
      child: contenido,
    );
  }

  Widget _errorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(LuvegiSpacing.md),
      decoration: BoxDecoration(
        color: LuvegiColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(LuvegiRadius.sm),
        border: Border.all(color: LuvegiColors.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: LuvegiColors.error),
          const SizedBox(width: LuvegiSpacing.sm),
          Expanded(
            child: Text(
              error!,
              style: LuvegiText.body.copyWith(
                color: LuvegiColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resumen() {
    return Wrap(
      spacing: LuvegiSpacing.sm,
      runSpacing: LuvegiSpacing.sm,
      children: [
        _chip('Registros', '${_filasFiltradas.length}'),
        _chip('Categoría', categoriaConsultada),
        if (_productoCtrl.text.trim().isNotEmpty)
          _chip('Producto', _productoCtrl.text.trim()),
      ],
    );
  }

  Widget _chip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: LuvegiColors.surfaceHover,
        borderRadius: BorderRadius.circular(LuvegiRadius.sm),
        border: Border.all(color: LuvegiColors.border),
      ),
      child: Text(
        '$label: $value',
        style: LuvegiText.caption.copyWith(
          color: LuvegiColors.textSecondary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _resultados(bool compacto) {
    if (cargando || exportando) return buildProgreso();
    if (filas.isEmpty) {
      return Center(
        child: LuvegiCard(
          maxWidth: 430,
          padding: const EdgeInsets.all(LuvegiSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.search_rounded,
                size: 42,
                color: LuvegiColors.textHint,
              ),
              const SizedBox(height: LuvegiSpacing.md),
              Text(
                categoriaConsultada.isEmpty
                    ? 'Ingresa una categoría y presiona Buscar.'
                    : 'No se encontraron productos con precio en esta categoría.',
                textAlign: TextAlign.center,
                style: LuvegiText.bodySecondary,
              ),
            ],
          ),
        ),
      );
    }
    if (_filasFiltradas.isEmpty) {
      return Center(
        child: LuvegiCard(
          maxWidth: 430,
          padding: const EdgeInsets.all(LuvegiSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.filter_alt_off_outlined,
                size: 42,
                color: LuvegiColors.textHint,
              ),
              const SizedBox(height: LuvegiSpacing.md),
              Text(
                'No hay productos que coincidan con el filtro.',
                textAlign: TextAlign.center,
                style: LuvegiText.bodySecondary,
              ),
            ],
          ),
        ),
      );
    }
    if (compacto) return _tarjetas();
    return LuvegiCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(LuvegiRadius.lg),
        child: _tabla(),
      ),
    );
  }

  Widget _paginador() {
    final total = _filasFiltradas.length;
    if (total <= _tamanoPagina) return const SizedBox.shrink();

    final paginas = _totalPaginas;
    final desde = _pagina * _tamanoPagina + 1;
    final hasta = ((_pagina + 1) * _tamanoPagina).clamp(0, total);

    return Padding(
      padding: const EdgeInsets.only(top: LuvegiSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text('$desde-$hasta de $total', style: LuvegiText.caption),
          const SizedBox(width: LuvegiSpacing.md),
          IconButton(
            tooltip: 'Anterior',
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: _pagina == 0 ? null : () => setState(() => _pagina--),
          ),
          Text('Página ${_pagina + 1} de $paginas', style: LuvegiText.caption),
          IconButton(
            tooltip: 'Siguiente',
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: _pagina >= paginas - 1
                ? null
                : () => setState(() => _pagina++),
          ),
        ],
      ),
    );
  }

  Widget _tabla() {
    return ScrollbarTheme(
      data: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(LuvegiColors.secondary),
        trackColor: WidgetStateProperty.all(LuvegiColors.border),
        radius: const Radius.circular(10),
        thickness: WidgetStateProperty.all(12),
        thumbVisibility: WidgetStateProperty.all(true),
        trackVisibility: WidgetStateProperty.all(true),
      ),
      child: DataTable2(
        minWidth: 1700,
        fixedTopRows: 1,
        headingRowHeight: 48,
        dataRowHeight: 52,
        columnSpacing: 10,
        horizontalMargin: 12,
        headingRowColor: WidgetStateProperty.all(LuvegiColors.menuHover),
        dataRowColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.hovered)
              ? LuvegiColors.surfaceHover
              : LuvegiColors.surface;
        }),
        border: TableBorder.all(color: LuvegiColors.border),
        columns: [
          _columna('Categoría', width: 200),
          _columna('Producto', size: ColumnSize.L),
          _columna('A la mano', width: 100),
          _columna('Entrante', width: 100),
          _columna('Saliente', width: 100),
          _columna('Disponible', width: 120),
          _columna('Precio Fijo', width: 90),
          _columna('Fecha Programada', width: 190),
          _columna('Lista de Precios', size: ColumnSize.L),
        ],
        rows: _filasVisibles.map((r) {
          return DataRow(
            cells: [
              DataCell(_celda(r.categoria)),
              DataCell(_celda(r.producto)),
              DataCell(_celda(_numero(r.aLaMano), align: TextAlign.right)),
              DataCell(_celda(_numero(r.entrante), align: TextAlign.right)),
              DataCell(_celda(_numero(r.saliente), align: TextAlign.right)),
              DataCell(_celda(_numero(r.disponible), align: TextAlign.right)),
              DataCell(_celda(_numero(r.precioFijo), align: TextAlign.right)),
              DataCell(_celdaFechas(r)),
              DataCell(_celda(r.listaPrecios)),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _tarjetas() => ListView.separated(
    padding: EdgeInsets.zero,
    itemCount: _filasVisibles.length,
    separatorBuilder: (_, _) => const SizedBox(height: 10),
    itemBuilder: (_, i) => _tarjeta(_filasVisibles[i]),
  );

  Widget _tarjeta(ReporteGrupoElectrogeno r) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(LuvegiSpacing.md),
      decoration: BoxDecoration(
        color: LuvegiColors.surface,
        borderRadius: BorderRadius.circular(LuvegiRadius.md),
        border: Border.all(color: LuvegiColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _seleccionable(
            r.producto.isEmpty ? '—' : r.producto,
            style: LuvegiText.body.copyWith(fontWeight: FontWeight.w700),
            maxLines: 3,
          ),
          const SizedBox(height: 4),
          _seleccionable(r.categoria, style: LuvegiText.caption),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          _fila('A la mano', _numero(r.aLaMano)),
          _fila('Entrante', _numero(r.entrante)),
          _fila('Saliente', _numero(r.saliente)),
          _fila('Disponible', _numero(r.disponible)),
          _fila('Precio fijo', _numero(r.precioFijo)),
          _filaFechas(r),
          _fila('Lista de precios', r.listaPrecios),
        ],
      ),
    );
  }

  Widget _fila(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: _seleccionable(
            label,
            style: LuvegiText.caption.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(child: _seleccionable(value, style: LuvegiText.body)),
      ],
    ),
  );

  Widget _filaFechas(ReporteGrupoElectrogeno r) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: _seleccionable(
            'Fecha programada',
            style: LuvegiText.caption.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(
          child: r.fechasProgramadas.isEmpty
              ? _seleccionable(
                  _fechaProgramada(r.fechaProgramada),
                  style: LuvegiText.body,
                )
              : Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _mostrarFechasProgramadas(r),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 0),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Ver fechas próximas (${r.fechasProgramadas.length})',
                      style: LuvegiText.body.copyWith(
                        color: LuvegiColors.secondary,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
        ),
      ],
    ),
  );

  Widget _celdaFechas(ReporteGrupoElectrogeno r) {
    if (r.fechasProgramadas.isEmpty) {
      return _celda(_fechaProgramada(r.fechaProgramada));
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: () => _mostrarFechasProgramadas(r),
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 0),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          'Ver fechas próximas (${r.fechasProgramadas.length})',
          style: LuvegiText.caption.copyWith(
            color: LuvegiColors.secondary,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }

  void _mostrarFechasProgramadas(ReporteGrupoElectrogeno r) {
    _cerrarFechas();
    final ancho = MediaQuery.sizeOf(context).width;
    final altoLista = (r.fechasProgramadas.length * 62.0).clamp(70.0, 420.0);

    final entry = OverlayEntry(
      builder: (_) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _cerrarFechas,
                child: const ColoredBox(color: Colors.black54),
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(LuvegiSpacing.lg),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: Material(
                    color: LuvegiColors.surface,
                    elevation: 8,
                    borderRadius: BorderRadius.circular(LuvegiRadius.lg),
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: ancho < 620 ? ancho - 32 : 560,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          LuvegiSpacing.lg,
                          LuvegiSpacing.md,
                          LuvegiSpacing.lg,
                          LuvegiSpacing.lg,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Ingresos por OC',
                                    style: LuvegiText.title.copyWith(
                                      fontSize: 20,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Cerrar',
                                  onPressed: _cerrarFechas,
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ],
                            ),
                            Text(
                              r.producto.isEmpty ? '—' : r.producto,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: LuvegiText.body.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              r.categoria,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LuvegiText.caption,
                            ),
                            const SizedBox(height: LuvegiSpacing.md),
                            SizedBox(
                              height: altoLista,
                              child: ListView.builder(
                                padding: EdgeInsets.zero,
                                itemCount: r.fechasProgramadas.length,
                                itemBuilder: (_, i) =>
                                    _itemIngreso(r.fechasProgramadas[i]),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    _overlayFechas = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  void _cerrarFechas() {
    final entry = _overlayFechas;
    if (entry == null) return;
    _overlayFechas = null;
    entry.remove();
  }

  Widget _itemIngreso(IngresoProgramado ingreso) {
    final oc = ingreso.oc.isEmpty
        ? (ingreso.referencia.isEmpty ? 'Sin OC' : ingreso.referencia)
        : ingreso.oc;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: LuvegiSpacing.sm),
      padding: const EdgeInsets.all(LuvegiSpacing.md),
      decoration: BoxDecoration(
        color: LuvegiColors.surfaceHover,
        borderRadius: BorderRadius.circular(LuvegiRadius.sm),
        border: Border.all(color: LuvegiColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.receipt_long_rounded,
            size: 18,
            color: LuvegiColors.secondary,
          ),
          const SizedBox(width: LuvegiSpacing.sm),
          Expanded(
            child: Text(
              'OC: $oc',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LuvegiText.body.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: LuvegiSpacing.sm),
          Text(
            '${_cantidad(ingreso.cantidad)} uds',
            style: LuvegiText.caption.copyWith(
              color: LuvegiColors.secondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: LuvegiSpacing.md),
          Text(
            _fechaProgramada(ingreso.fecha),
            style: LuvegiText.caption.copyWith(
              color: LuvegiColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  DataColumn2 _columna(
    String texto, {
    double? width,
    ColumnSize size = ColumnSize.M,
  }) {
    return DataColumn2(
      fixedWidth: width,
      size: size,
      label: _seleccionable(
        texto,
        style: LuvegiText.caption.copyWith(
          color: LuvegiColors.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _seleccionable(
    String texto, {
    TextStyle? style,
    int maxLines = 2,
    TextAlign align = TextAlign.left,
  }) {
    return SelectableText(
      texto,
      maxLines: maxLines,
      textAlign: align,
      style: style,
    );
  }

  Widget _celda(String texto, {TextAlign align = TextAlign.left}) {
    return _seleccionable(
      texto,
      align: align,
      style: LuvegiText.caption.copyWith(
        color: LuvegiColors.textPrimary,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}
