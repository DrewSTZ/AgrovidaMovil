import 'package:flutter/material.dart';

import '../models/borradores_campo.dart';
import '../models/terreno.dart';
import '../models/trabajador_asignable.dart';
import '../theme/agrovida_motion.dart';
import 'parcel_shape_thumbnail.dart';
import 'propietario_selector_field.dart';
import 'trabajadores_asignables_dialog.dart';

class TerrenoFormResult {
  const TerrenoFormResult({
    required this.terreno,
    required this.asignados,
    this.esBorrador = false,
  });

  final Terreno terreno;
  final List<TrabajadorAsignable> asignados;
  final bool esBorrador;

  List<String> get trabajadoresPublicIds =>
      asignados.map((cuenta) => cuenta.publicId).toList(growable: false);
}

typedef GuardarBorradorTerreno =
    Future<void> Function(TerrenoFormResult formulario);

Future<TerrenoFormResult?> showTerrenoFormDialog(
  BuildContext context, {
  Terreno? terreno,
  BorradorTerreno? borrador,
  double? latitud,
  double? longitud,
  List<PuntoBorde> limite = const [],
  List<String> propietariosExistentes = const [],
  CargarTrabajadoresAsignables? cargarAsignables,
  GuardarBorradorTerreno? guardarBorrador,
}) {
  return showDialog<TerrenoFormResult>(
    context: context,
    animationStyle: AgroVidaMotion.surface(context),
    builder: (context) => _TerrenoFormDialog(
      terreno: terreno,
      borrador: borrador,
      latitud: latitud,
      longitud: longitud,
      limite: limite,
      propietariosExistentes: propietariosExistentes,
      cargarAsignables: cargarAsignables,
      guardarBorrador: guardarBorrador,
    ),
  );
}

class _TerrenoFormDialog extends StatefulWidget {
  const _TerrenoFormDialog({
    this.terreno,
    this.borrador,
    this.latitud,
    this.longitud,
    this.limite = const [],
    this.propietariosExistentes = const [],
    this.cargarAsignables,
    this.guardarBorrador,
  });

  final Terreno? terreno;
  final BorradorTerreno? borrador;
  final double? latitud;
  final double? longitud;
  final List<PuntoBorde> limite;
  final List<String> propietariosExistentes;
  final CargarTrabajadoresAsignables? cargarAsignables;
  final GuardarBorradorTerreno? guardarBorrador;

  @override
  State<_TerrenoFormDialog> createState() => _TerrenoFormDialogState();
}

class _TerrenoFormDialogState extends State<_TerrenoFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fincaNombreController;
  late final TextEditingController _fincaDescripcionController;
  late final TextEditingController _nombreController;
  late final TextEditingController _descripcionController;
  late final TextEditingController _propietarioController;
  late final TextEditingController _latitudController;
  late final TextEditingController _longitudController;
  List<TrabajadorAsignable> _asignados = const [];
  bool _guardando = false;
  String? _errorBorrador;

  @override
  void initState() {
    super.initState();
    final terreno = widget.borrador?.terreno ?? widget.terreno;
    _asignados = widget.borrador?.asignados ?? const [];
    _fincaNombreController = TextEditingController(
      text: terreno == null
          ? ''
          : (terreno.fincaNombre.isNotEmpty || widget.borrador != null
                ? terreno.fincaNombre
                : terreno.nombre),
    );
    _fincaDescripcionController = TextEditingController(
      text: terreno?.fincaDescripcion ?? '',
    );
    _nombreController = TextEditingController(text: terreno?.nombre ?? '');
    _descripcionController = TextEditingController(
      text: terreno?.descripcion ?? '',
    );
    _propietarioController = TextEditingController(
      text: terreno?.propietario ?? '',
    );
    _latitudController = TextEditingController(
      text: (terreno?.latitud ?? widget.latitud)?.toStringAsFixed(6) ?? '',
    );
    _longitudController = TextEditingController(
      text: (terreno?.longitud ?? widget.longitud)?.toStringAsFixed(6) ?? '',
    );
  }

  @override
  void dispose() {
    _fincaNombreController.dispose();
    _fincaDescripcionController.dispose();
    _nombreController.dispose();
    _descripcionController.dispose();
    _propietarioController.dispose();
    _latitudController.dispose();
    _longitudController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.terreno != null;
    final limite = widget.borrador?.terreno.limite ?? widget.limite;

    return PopScope(
      canPop: !_guardando,
      child: AlertDialog(
        title: Text(
          editing
              ? 'Editar terreno'
              : widget.borrador == null
              ? 'Nuevo terreno'
              : 'Borrador de terreno',
        ),
        content: SizedBox(
          width: 420,
          child: AbsorbPointer(
            absorbing: _guardando,
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!editing && limite.length >= 3) ...[
                      Card(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerLow,
                        child: ListTile(
                          leading: ParcelShapeThumbnail(
                            points: limite,
                            size: 42,
                          ),
                          title: const Text('Perímetro en el mapa'),
                          subtitle: Text(
                            '${limite.length} vértices registrados',
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _fincaNombreController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nombre de la finca',
                        prefixIcon: Icon(Icons.agriculture_outlined),
                      ),
                      validator: _requiredValidator,
                    ),
                    const SizedBox(height: 12),
                    PropietarioSelectorField(
                      controller: _propietarioController,
                      propietarios: widget.propietariosExistentes,
                      validator: _requiredValidator,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _fincaDescripcionController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Descripción de la finca (opcional)',
                        prefixIcon: Icon(Icons.notes_outlined),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Datos de la parcela',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _nombreController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nombre del terreno',
                        prefixIcon: Icon(Icons.grid_view_outlined),
                      ),
                      validator: _requiredValidator,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descripcionController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Descripción de la parcela (opcional)',
                        prefixIcon: Icon(Icons.notes_outlined),
                      ),
                    ),
                    if (!editing && widget.cargarAsignables != null) ...[
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Equipo de campo',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: _seleccionarAsignados,
                          icon: const Icon(Icons.group_add_outlined),
                          label: const Text('Asignar parcela'),
                        ),
                      ),
                      if (_asignados.isNotEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _asignados
                                .map((cuenta) => cuenta.nombreVisible)
                                .join(', '),
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _latitudController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Latitud'),
                      validator: (value) => _coordinateValidator(
                        value,
                        min: -90,
                        max: 90,
                        label: 'latitud',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _longitudController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Longitud'),
                      validator: (value) => _coordinateValidator(
                        value,
                        min: -180,
                        max: 180,
                        label: 'longitud',
                      ),
                    ),
                    if (!editing &&
                        widget.borrador == null &&
                        widget.latitud == null) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Delimita el área del terreno en el mapa para completar las coordenadas.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (_errorBorrador case final error?) ...[
                      const SizedBox(height: 12),
                      Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _guardando ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          if (widget.guardarBorrador != null && !editing)
            OutlinedButton(
              onPressed: _guardando ? null : _guardarComoBorrador,
              child: const Text('Guardar borrador'),
            ),
          FilledButton(
            onPressed: _guardando ? null : _save,
            child: Text(editing ? 'Guardar cambios' : 'Crear terreno'),
          ),
        ],
      ),
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Este campo es obligatorio.';
    }
    return null;
  }

  String? _coordinateValidator(
    String? value, {
    required double min,
    required double max,
    required String label,
  }) {
    final parsed = _parseCoordinate(value);
    if (parsed == null || !parsed.isFinite) return 'Escribe una $label válida.';
    if (parsed < min || parsed > max) return 'La $label está fuera de rango.';
    return null;
  }

  double? _parseCoordinate(String? value) {
    return double.tryParse((value ?? '').trim().replaceAll(',', '.'));
  }

  Future<void> _seleccionarAsignados() async {
    final cargar = widget.cargarAsignables;
    if (cargar == null) return;
    final seleccionados = await showTrabajadoresAsignablesDialog(
      context,
      cargar: cargar,
      seleccionados: _asignados,
    );
    if (!mounted || seleccionados == null) return;
    setState(() => _asignados = seleccionados);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, _resultado());
  }

  TerrenoFormResult _resultado({bool esBorrador = false}) {
    final original = widget.borrador?.terreno ?? widget.terreno;
    return TerrenoFormResult(
      esBorrador: esBorrador,
      asignados: _asignados,
      terreno: Terreno(
        id: original?.id,
        parcelaPublicId: original?.parcelaPublicId ?? '',
        trabajadorPublicId: original?.trabajadorPublicId ?? '',
        trabajadoresAsignados: original?.trabajadoresAsignados,
        accesoAdministrativo: original?.accesoAdministrativo,
        nombre: _nombreController.text.trim(),
        propietario: _propietarioController.text.trim().replaceAll(
          RegExp(r'\s+'),
          ' ',
        ),
        fincaNombre: _fincaNombreController.text.trim(),
        fincaDescripcion: _fincaDescripcionController.text.trim(),
        descripcion: _descripcionController.text.trim(),
        latitud: _parseCoordinate(_latitudController.text)!,
        longitud: _parseCoordinate(_longitudController.text)!,
        creadoEn: original?.creadoEn ?? DateTime.now(),
        limite: original?.limite ?? widget.limite,
      ),
    );
  }

  Future<void> _guardarComoBorrador() async {
    if (_guardando) return;
    final error =
        _coordinateValidator(
          _latitudController.text,
          min: -90,
          max: 90,
          label: 'latitud',
        ) ??
        _coordinateValidator(
          _longitudController.text,
          min: -180,
          max: 180,
          label: 'longitud',
        );
    if (error != null) {
      setState(() => _errorBorrador = error);
      return;
    }
    final formulario = _resultado(esBorrador: true);
    setState(() {
      _guardando = true;
      _errorBorrador = null;
    });
    try {
      await widget.guardarBorrador!(formulario);
      if (mounted) Navigator.pop(context, formulario);
    } catch (_) {
      if (mounted) {
        setState(() => _errorBorrador = 'No se pudo guardar el borrador.');
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }
}
