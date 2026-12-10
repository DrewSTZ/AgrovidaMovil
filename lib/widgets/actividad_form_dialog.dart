import 'package:flutter/material.dart';

import '../theme/agrovida_motion.dart';

import '../data/actividad_repository.dart';
import '../models/actividad.dart';
import '../models/actividad_catalogo.dart';
import '../models/borradores_campo.dart';
import '../models/trabajador_asignable.dart';

Future<ActividadApiResult?> showActividadFormDialog(
  BuildContext context, {
  required ActividadCatalogo catalogo,
  required Future<ActividadApiResult> Function(Actividad actividad) guardar,
  String? parcelaInicial,
  DatosBorradorActividad? borrador,
  Future<void> Function(DatosBorradorActividad)? guardarBorrador,
  bool puedeRegistrar = true,
}) {
  return showDialog<ActividadApiResult>(
    context: context,
    animationStyle: AgroVidaMotion.surface(context),
    barrierDismissible: false,
    builder: (_) => _ActividadFormDialog(
      catalogo: catalogo,
      guardar: guardar,
      parcelaInicial: parcelaInicial,
      borrador: borrador,
      guardarBorrador: guardarBorrador,
      puedeRegistrar: puedeRegistrar,
    ),
  );
}

class _ActividadFormDialog extends StatefulWidget {
  const _ActividadFormDialog({
    required this.catalogo,
    required this.guardar,
    this.parcelaInicial,
    this.borrador,
    this.guardarBorrador,
    required this.puedeRegistrar,
  });

  final ActividadCatalogo catalogo;
  final Future<ActividadApiResult> Function(Actividad) guardar;
  final String? parcelaInicial;
  final DatosBorradorActividad? borrador;
  final Future<void> Function(DatosBorradorActividad)? guardarBorrador;
  final bool puedeRegistrar;

  @override
  State<_ActividadFormDialog> createState() => _ActividadFormDialogState();
}

class _ActividadFormDialogState extends State<_ActividadFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titulo = TextEditingController();
  final _descripcion = TextEditingController();
  ParcelaActividad? _parcela;
  String? _responsable;
  String? _ciclo;
  String? _tipo;
  PrioridadActividad _prioridad = PrioridadActividad.media;
  DateTime? _fecha;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final borrador = widget.borrador;
    final id = (borrador?.parcelaId ?? widget.parcelaInicial)
        ?.trim()
        .toLowerCase();
    _parcela = widget.catalogo.parcelas
        .where((parcela) => parcela.publicId.toLowerCase() == id)
        .firstOrNull;
    _responsable = borrador?.responsableId;
    _ciclo = borrador?.cicloId;
    _tipo = borrador?.tipo;
    _fecha = borrador?.fecha;
    _prioridad = borrador?.prioridad ?? PrioridadActividad.media;
    _titulo.text = borrador?.titulo ?? '';
    _descripcion.text = borrador?.descripcion ?? '';
  }

  @override
  void dispose() {
    _titulo.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parcela = _parcela;
    final empleados = parcela == null
        ? const <TrabajadorAsignable>[]
        : widget.catalogo.empleados.where(parcela.admite).toList();
    final ciclos = parcela?.ciclos ?? const <CicloActividad>[];
    final responsableVisible =
        empleados.any((empleado) => empleado.publicId == _responsable)
        ? _responsable
        : null;
    final cicloVisible = ciclos.any((ciclo) => ciclo.publicId == _ciclo)
        ? _ciclo
        : null;
    final fecha = _fecha;
    final localizations = MaterialLocalizations.of(context);
    final fechaTexto = fecha == null
        ? 'Selecciona fecha y hora'
        : '${localizations.formatCompactDate(fecha)} · '
              '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(fecha))}';

    return PopScope(
      canPop: !_guardando,
      child: AlertDialog(
        title: Text(
          widget.borrador == null ? 'Nueva actividad' : 'Borrador de actividad',
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  if (!widget.puedeRegistrar)
                    const Text(
                      'Puedes guardar el borrador en el teléfono. Vuelve a abrirlo con conexión al servidor para registrar la actividad.',
                    ),
                  DropdownButtonFormField<ParcelaActividad>(
                    initialValue: parcela,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Parcela *'),
                    items: [
                      for (final opcion in widget.catalogo.parcelas)
                        DropdownMenuItem(
                          value: opcion,
                          child: Text(
                            opcion.nombre,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _guardando ? null : _cambiarParcela,
                    validator: (value) =>
                        value == null ? 'Selecciona una parcela.' : null,
                  ),
                  DropdownButtonFormField<String>(
                    key: ValueKey(('responsable', parcela?.publicId)),
                    isExpanded: true,
                    initialValue: responsableVisible,
                    decoration: InputDecoration(
                      labelText: 'Responsable *',
                      helperMaxLines: 2,
                      helperText: parcela == null
                          ? 'Primero selecciona una parcela.'
                          : empleados.isEmpty
                          ? 'No hay responsables disponibles para esta parcela.'
                          : parcela.responsablesPublicIds == null
                          ? 'Listado general de trabajadores y supervisores.'
                          : null,
                    ),
                    items: [
                      for (final empleado in empleados)
                        DropdownMenuItem<String>(
                          value: empleado.publicId,
                          child: Text(
                            '${empleado.nombreVisible} · ${empleado.rol}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _guardando || empleados.isEmpty
                        ? null
                        : (value) => setState(() => _responsable = value),
                    validator: (value) =>
                        value == null ? 'Selecciona un responsable.' : null,
                  ),
                  DropdownButtonFormField<String>(
                    key: ValueKey(('ciclo', parcela?.publicId)),
                    initialValue: cicloVisible,
                    hint: const Text('Sin ciclo asociado'),
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Ciclo de cultivo',
                      helperMaxLines: 2,
                      helperText:
                          _ciclo != null &&
                              cicloVisible == null &&
                              widget.puedeRegistrar
                          ? 'El ciclo guardado ya no está disponible.'
                          : parcela != null && ciclos.isEmpty
                          ? parcela.ciclos == null
                                ? 'El servidor aún no envía los ciclos de esta parcela.'
                                : 'Esta parcela no tiene ciclos disponibles.'
                          : null,
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        child: Text('Sin ciclo asociado'),
                      ),
                      for (final ciclo in ciclos)
                        DropdownMenuItem(
                          value: ciclo.publicId,
                          child: Text(
                            ciclo.nombre,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _guardando || ciclos.isEmpty
                        ? null
                        : (value) => setState(() => _ciclo = value),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: tiposActividad.containsKey(_tipo)
                        ? _tipo
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de actividad *',
                    ),
                    items: [
                      for (final tipo in tiposActividad.entries)
                        DropdownMenuItem(
                          value: tipo.key,
                          child: Text(tipo.value),
                        ),
                    ],
                    onChanged: _guardando
                        ? null
                        : (value) => setState(() => _tipo = value),
                    validator: (value) =>
                        value == null ? 'Selecciona un tipo.' : null,
                  ),
                  DropdownButtonFormField<PrioridadActividad>(
                    initialValue: _prioridad,
                    decoration: const InputDecoration(labelText: 'Prioridad *'),
                    items: [
                      for (final prioridad in PrioridadActividad.values)
                        DropdownMenuItem(
                          value: prioridad,
                          child: Text(prioridad.label),
                        ),
                    ],
                    onChanged: _guardando
                        ? null
                        : (value) => setState(() => _prioridad = value!),
                  ),
                  FormField<DateTime>(
                    validator: (_) => _fecha == null
                        ? 'Selecciona la fecha y la hora.'
                        : null,
                    builder: (field) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Fecha programada *'),
                        OutlinedButton.icon(
                          onPressed: _guardando
                              ? null
                              : () => _elegirFecha(field),
                          icon: const Icon(Icons.calendar_month_outlined),
                          label: Text(fechaTexto),
                        ),
                        if (field.errorText case final String error)
                          Text(
                            error,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextFormField(
                    controller: _titulo,
                    readOnly: _guardando,
                    maxLength: 150,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Título *'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Escribe un título.'
                        : null,
                  ),
                  TextFormField(
                    controller: _descripcion,
                    readOnly: _guardando,
                    minLines: 3,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Descripción',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_error case final String error)
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _guardando ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          if (widget.guardarBorrador != null)
            OutlinedButton(
              onPressed: _guardando ? null : _guardarBorrador,
              child: const Text('Guardar borrador'),
            ),
          if (widget.puedeRegistrar)
            FilledButton(
              onPressed: _guardando ? null : _guardar,
              child: Text(_guardando ? 'Guardando…' : 'Crear actividad'),
            ),
        ],
      ),
    );
  }

  void _cambiarParcela(ParcelaActividad? parcela) => setState(() {
    _parcela = parcela;
    _responsable = null;
    _ciclo = null;
  });

  Future<void> _elegirFecha(FormFieldState<DateTime> field) async {
    final ahora = DateTime.now();
    final fechaGuardada = _fecha ?? ahora;
    final minima = ahora.subtract(const Duration(days: 1));
    final maxima = ahora.add(const Duration(days: 730));
    final inicial = fechaGuardada.isBefore(minima)
        ? minima
        : fechaGuardada.isAfter(maxima)
        ? maxima
        : fechaGuardada;
    final fecha = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: minima,
      lastDate: maxima,
    );
    if (!mounted || fecha == null) return;
    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(inicial),
    );
    if (!mounted || hora == null) return;
    final programada = DateTime(
      fecha.year,
      fecha.month,
      fecha.day,
      hora.hour,
      hora.minute,
    );
    setState(() => _fecha = programada);
    field.didChange(programada);
  }

  Future<void> _guardar() async {
    if (_guardando || !_formKey.currentState!.validate()) return;
    final actividad = Actividad(
      parcelaPublicId: _parcela!.publicId,
      responsablePublicId: _responsable!,
      cicloPublicId:
          _parcela!.ciclos?.any((ciclo) => ciclo.publicId == _ciclo) == true
          ? _ciclo!
          : '',
      tipo: _tipo!,
      titulo: _titulo.text.trim(),
      descripcion: _descripcion.text.trim(),
      prioridad: _prioridad,
      estado: EstadoActividad.asignada,
      fecha: _fecha!,
      creadoEn: DateTime.now(),
    );
    await _procesar(() => widget.guardar(actividad));
  }

  Future<void> _guardarBorrador() async {
    final borrador = widget.borrador;
    final parcelaId =
        _parcela?.publicId ?? borrador?.parcelaId ?? widget.parcelaInicial;
    final datos = DatosBorradorActividad(
      parcelaId: parcelaId,
      responsableId: _responsable,
      cicloId: _ciclo,
      tipo: _tipo,
      fecha: _fecha,
      prioridad: _prioridad,
      titulo: _titulo.text.trim(),
      descripcion: _descripcion.text.trim(),
    );
    await _procesar(() async {
      try {
        await widget.guardarBorrador!(datos);
        return const ActividadApiResult(
          isSuccess: true,
          message: 'Borrador guardado en el teléfono.',
        );
      } catch (_) {
        return const ActividadApiResult(
          isSuccess: false,
          message: 'No se pudo guardar el borrador.',
        );
      }
    });
  }

  Future<void> _procesar(Future<ActividadApiResult> Function() guardar) async {
    if (_guardando) return;
    setState(() {
      _guardando = true;
      _error = null;
    });

    try {
      final resultado = await guardar();
      if (!mounted) return;
      if (resultado.isSuccess) {
        Navigator.pop(context, resultado);
      } else {
        setState(() => _error = resultado.message);
      }
    } on Exception {
      if (mounted) {
        setState(() => _error = 'No se pudo registrar la actividad.');
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }
}
