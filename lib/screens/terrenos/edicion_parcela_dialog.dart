import 'package:flutter/material.dart';

import '../../models/borradores_campo.dart';
import '../../models/terreno.dart';
import '../../state/borradores_campo.dart';
import '../../state/terreno_creation.dart';
import '../../theme/agrovida_motion.dart';

Future<void> mostrarEdicionParcela(
  BuildContext context, {
  required Terreno terreno,
  required BorradoresCampo borradores,
  required PublicarEdicionTerreno publicar,
}) async {
  await borradores.listo;
  if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) return;
  await showDialog<void>(
    context: context,
    animationStyle: AgroVidaMotion.surface(context),
    barrierDismissible: false,
    builder: (_) => _EdicionParcelaDialog(
      terreno: terreno,
      borrador: borradores.edicionTerreno(terreno.parcelaPublicId),
      borradores: borradores,
      publicar: publicar,
    ),
  );
}

class _EdicionParcelaDialog extends StatefulWidget {
  const _EdicionParcelaDialog({
    required this.terreno,
    required this.borrador,
    required this.borradores,
    required this.publicar,
  });

  final Terreno terreno;
  final BorradorTerreno? borrador;
  final BorradoresCampo borradores;
  final PublicarEdicionTerreno publicar;

  @override
  State<_EdicionParcelaDialog> createState() => _EdicionParcelaDialogState();
}

class _EdicionParcelaDialogState extends State<_EdicionParcelaDialog> {
  final _formulario = GlobalKey<FormState>();
  late final _original = widget.borrador?.original ?? widget.terreno;
  late final _nombre = TextEditingController(
    text: widget.borrador?.terreno.nombre ?? widget.terreno.nombre,
  );
  late final _descripcion = TextEditingController(
    text: widget.borrador?.terreno.descripcion ?? widget.terreno.descripcion,
  );
  bool _guardando = false;
  String? _aviso;

  @override
  void dispose() {
    _nombre.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_guardando,
    child: AlertDialog(
      scrollable: true,
      title: Text(
        widget.borrador == null ? 'Editar terreno' : 'Borrador de edición',
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formulario,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (widget.terreno.fincaNombre.isNotEmpty)
                Text(widget.terreno.fincaNombre),
              TextFormField(
                controller: _nombre,
                readOnly: _guardando,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre del terreno',
                ),
                validator: (valor) => valor == null || valor.trim().isEmpty
                    ? 'Escribe el nombre de la parcela.'
                    : null,
              ),
              TextFormField(
                controller: _descripcion,
                readOnly: _guardando,
                textCapitalization: TextCapitalization.sentences,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Descripción de la parcela',
                ),
              ),
              if (_guardando) const LinearProgressIndicator(),
              if (_aviso case final aviso?) Text(aviso),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        OutlinedButton(
          onPressed: _guardando ? null : () => _guardar(publicar: false),
          child: const Text('Guardar borrador'),
        ),
        FilledButton(
          onPressed: _guardando ? null : () => _guardar(publicar: true),
          child: const Text('Guardar cambios'),
        ),
      ],
    ),
  );

  Future<void> _guardar({required bool publicar}) async {
    if (_guardando || (publicar && !_formulario.currentState!.validate())) {
      return;
    }
    final editado = _original.copyWith(
      nombre: _nombre.text == _original.nombre
          ? _original.nombre
          : _nombre.text.trim(),
      descripcion: _descripcion.text == _original.descripcion
          ? _original.descripcion
          : _descripcion.text.trim(),
    );
    setState(() {
      _guardando = true;
      _aviso = null;
    });
    var borradorGuardado = false;
    try {
      await widget.borradores.guardarEdicionTerreno(
        original: _original,
        cambios: editado,
      );
      borradorGuardado = true;
      if (!mounted) return;
      if (!publicar) {
        _cerrar('Borrador de edición guardado en el teléfono.');
        return;
      }

      final borrador = widget.borradores.edicionTerreno(
        editado.parcelaPublicId,
      )!;
      final resultado = await widget.publicar(
        borrador.original!,
        borrador.terreno,
        confirmarConflictos: (actual, campos) =>
            _confirmar(actual, editado, campos),
      );
      if (!mounted) return;
      if (!resultado.isSuccess) {
        setState(
          () => _aviso = '${resultado.message} El borrador sigue guardado.',
        );
        return;
      }

      try {
        await widget.borradores.eliminarTerreno(borrador.id);
        if (mounted) _cerrar(resultado.message);
      } catch (_) {
        if (mounted) {
          _cerrar(
            'La parcela está actualizada. El borrador sigue en este teléfono.',
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _aviso = borradorGuardado
              ? 'No se pudo publicar la edición. El borrador sigue guardado.'
              : 'No se pudo guardar el borrador en el teléfono.',
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<bool> _confirmar(
    Terreno actual,
    Terreno editado,
    List<String> campos,
  ) async {
    if (!mounted) return false;
    String valor(Terreno terreno, String campo) =>
        campo == 'Nombre' ? terreno.nombre : terreno.descripcion;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: const Text('La parcela cambió en el servidor'),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                for (final campo in campos) ...[
                  Text(campo, style: Theme.of(context).textTheme.titleSmall),
                  Text('En el servidor · ${valor(actual, campo)}'),
                  Text('En tu borrador · ${valor(editado, campo)}'),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Volver al borrador'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Aplicar mi edición'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _cerrar(String mensaje) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(mensaje)));
    Navigator.pop(context);
  }
}
