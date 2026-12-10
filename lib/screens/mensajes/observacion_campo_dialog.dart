import 'package:flutter/material.dart';

import '../../models/observacion_campo.dart';
import '../../theme/agrovida_motion.dart';
import '../../widgets/agrovida_badge.dart';

Future<void> mostrarFormularioObservacion(
  BuildContext context, {
  required String parcelaPublicId,
  required String parcelaNombre,
  bool cicloActivoConfirmado = false,
  required Future<void> Function(ObservacionCampo observacion) guardar,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _FormularioObservacion(
      parcelaPublicId: parcelaPublicId,
      parcelaNombre: parcelaNombre,
      cicloActivoConfirmado: cicloActivoConfirmado,
      guardar: guardar,
    ),
  ),
);

class _FormularioObservacion extends StatefulWidget {
  const _FormularioObservacion({
    required this.parcelaPublicId,
    required this.parcelaNombre,
    required this.cicloActivoConfirmado,
    required this.guardar,
  });

  final String parcelaPublicId;
  final String parcelaNombre;
  final bool cicloActivoConfirmado;
  final Future<void> Function(ObservacionCampo) guardar;

  @override
  State<_FormularioObservacion> createState() => _FormularioObservacionState();
}

class _FormularioObservacionState extends State<_FormularioObservacion> {
  final _formulario = GlobalKey<FormState>();
  final _titulo = TextEditingController();
  final _texto = TextEditingController();
  CategoriaObservacionCampo _categoria = CategoriaObservacionCampo.general;
  bool _requiereAtencion = false;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _titulo.dispose();
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_guardando,
    child: Scaffold(
      appBar: AppBar(title: const Text('Observación de campo')),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formulario,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              AgroVidaEntrance(
                child: Card(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      spacing: 8,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Parcela · ${widget.parcelaNombre}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (widget.cicloActivoConfirmado)
                          const AgroVidaBadge(
                            label: 'Ciclo activo',
                            icon: Icons.eco_outlined,
                            tone: AgroVidaBadgeTone.success,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<CategoriaObservacionCampo>(
                initialValue: _categoria,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: [
                  for (final categoria in CategoriaObservacionCampo.values)
                    DropdownMenuItem(
                      value: categoria,
                      child: Text(categoria.nombre),
                    ),
                ],
                onChanged: _guardando
                    ? null
                    : (categoria) =>
                          setState(() => _categoria = categoria ?? _categoria),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titulo,
                enabled: !_guardando,
                maxLength: ObservacionCampo.maximoTitulo,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Título',
                  counterText: '',
                ),
                validator: ObservacionCampo.validarTitulo,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _texto,
                enabled: !_guardando,
                minLines: 3,
                maxLines: 5,
                maxLength: ObservacionCampo.maximoTexto,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Descripción',
                  alignLabelWithHint: true,
                ),
                validator: ObservacionCampo.validarTexto,
              ),
              const SizedBox(height: 12),
              Card(
                child: SwitchListTile(
                  title: const Text('Requiere atención'),
                  value: _requiereAtencion,
                  onChanged: _guardando
                      ? null
                      : (valor) => setState(() => _requiereAtencion = valor),
                ),
              ),
              if (_error case final error?)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: _guardando ? null : _registrar,
          icon: const Icon(Icons.note_add_outlined),
          label: Text(_guardando ? 'Guardando…' : 'Registrar y enviar'),
        ),
      ),
    ),
  );

  Future<void> _registrar() async {
    if (_guardando || !_formulario.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await widget.guardar(
        ObservacionCampo(
          parcelaPublicId: widget.parcelaPublicId,
          titulo: _titulo.text.trim(),
          texto: _texto.text.trim(),
          categoria: _categoria,
          requiereAtencion: _requiereAtencion,
        ),
      );
      if (mounted) Navigator.pop(context);
    } on ArgumentError catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } on Exception {
      if (mounted) {
        setState(() => _error = 'No se pudo guardar la observación.');
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }
}
