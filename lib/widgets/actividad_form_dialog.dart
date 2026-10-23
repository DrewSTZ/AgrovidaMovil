import 'package:flutter/material.dart';

import '../models/actividad.dart';

class ActividadFormResult {
  const ActividadFormResult({
    required this.responsablePublicId,
    required this.tipo,
    required this.titulo,
    required this.descripcion,
    required this.prioridad,
    required this.fechaProgramada,
  });

  final String responsablePublicId;
  final String tipo;
  final String titulo;
  final String descripcion;
  final PrioridadActividad prioridad;
  final DateTime fechaProgramada;
}

Future<ActividadFormResult?> showActividadFormDialog(
  BuildContext context, {
  required String parcelaNombre,
  required String defaultResponsablePublicId,
}) {
  return showDialog<ActividadFormResult>(
    context: context,
    builder: (_) => _ActividadFormDialog(
      parcelaNombre: parcelaNombre,
      defaultResponsablePublicId: defaultResponsablePublicId,
    ),
  );
}

class _ActividadFormDialog extends StatefulWidget {
  const _ActividadFormDialog({
    required this.parcelaNombre,
    required this.defaultResponsablePublicId,
  });

  final String parcelaNombre;
  final String defaultResponsablePublicId;

  @override
  State<_ActividadFormDialog> createState() => _ActividadFormDialogState();
}

class _ActividadFormDialogState extends State<_ActividadFormDialog> {
  static const _tipos = <(String, String)>[
    ('RIEGO', 'Riego'),
    ('FERTILIZACION', 'Fertilización'),
    ('CONTROL_PLAGAS', 'Control de plagas'),
    ('INSPECCION', 'Inspección'),
    ('COSECHA', 'Cosecha'),
    ('OTRO', 'Otro'),
  ];

  final _formKey = GlobalKey<FormState>();
  final _tituloController = TextEditingController();
  final _descripcionController = TextEditingController();
  late final TextEditingController _responsableController;
  String _tipo = _tipos.first.$1;
  PrioridadActividad _prioridad = PrioridadActividad.media;
  DateTime _fechaProgramada = DateTime.now().add(const Duration(hours: 1));

  @override
  void initState() {
    super.initState();
    _responsableController = TextEditingController(
      text: widget.defaultResponsablePublicId,
    );
  }

  @override
  void dispose() {
    _tituloController.dispose();
    _descripcionController.dispose();
    _responsableController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Nueva actividad'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.grid_view_rounded, color: colors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Parcela vinculada',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              widget.parcelaNombre,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _tituloController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Título',
                    hintText: 'Ej. Riego de parcela norte',
                    prefixIcon: Icon(Icons.title_rounded),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Escribe un título para la actividad.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _tipo,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de actividad',
                    prefixIcon: Icon(Icons.agriculture_outlined),
                  ),
                  items: [
                    for (final tipo in _tipos)
                      DropdownMenuItem(value: tipo.$1, child: Text(tipo.$2)),
                  ],
                  onChanged: (tipo) {
                    if (tipo != null) setState(() => _tipo = tipo);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<PrioridadActividad>(
                  isExpanded: true,
                  initialValue: _prioridad,
                  decoration: const InputDecoration(
                    labelText: 'Prioridad',
                    prefixIcon: Icon(Icons.flag_outlined),
                  ),
                  items: [
                    for (final prioridad in PrioridadActividad.values)
                      DropdownMenuItem(
                        value: prioridad,
                        child: Text(prioridad.label),
                      ),
                  ],
                  onChanged: (prioridad) {
                    if (prioridad != null) {
                      setState(() => _prioridad = prioridad);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _responsableController,
                  decoration: const InputDecoration(
                    labelText: 'ID público del responsable',
                    helperText: 'Por defecto se usa tu cuenta.',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  autocorrect: false,
                  enableSuggestions: false,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Indica quién será responsable.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descripcionController,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Descripción',
                    hintText: 'Describe qué debe realizarse',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Describe la actividad programada.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _seleccionarFecha,
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text('Fecha: $_fechaTexto'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _seleccionarHora,
                      icon: const Icon(Icons.schedule_outlined),
                      label: Text('Hora: $_horaTexto'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _guardar,
          icon: const Icon(Icons.add_task_outlined),
          label: const Text('Crear actividad'),
        ),
      ],
    );
  }

  String get _fechaTexto {
    return '${_fechaProgramada.day.toString().padLeft(2, '0')}/'
        '${_fechaProgramada.month.toString().padLeft(2, '0')}/'
        '${_fechaProgramada.year}';
  }

  String get _horaTexto {
    return '${_fechaProgramada.hour.toString().padLeft(2, '0')}:'
        '${_fechaProgramada.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _seleccionarFecha() async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fechaProgramada,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (fecha == null || !mounted) return;
    setState(() {
      _fechaProgramada = DateTime(
        fecha.year,
        fecha.month,
        fecha.day,
        _fechaProgramada.hour,
        _fechaProgramada.minute,
      );
    });
  }

  Future<void> _seleccionarHora() async {
    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_fechaProgramada),
    );
    if (hora == null || !mounted) return;
    setState(() {
      _fechaProgramada = DateTime(
        _fechaProgramada.year,
        _fechaProgramada.month,
        _fechaProgramada.day,
        hora.hour,
        hora.minute,
      );
    });
  }

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      ActividadFormResult(
        responsablePublicId: _responsableController.text.trim(),
        tipo: _tipo,
        titulo: _tituloController.text.trim(),
        descripcion: _descripcionController.text.trim(),
        prioridad: _prioridad,
        fechaProgramada: _fechaProgramada,
      ),
    );
  }
}
