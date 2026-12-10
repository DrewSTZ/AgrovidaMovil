import 'package:flutter/material.dart';

import '../models/borradores_campo.dart';
import '../state/borradores_campo.dart';

class AccionEnvioBorrador extends StatelessWidget {
  const AccionEnvioBorrador({
    super.key,
    required this.borradores,
    required this.id,
    required this.completo,
    required this.disponible,
    required this.ocupado,
    required this.eliminar,
  });

  final BorradoresCampo borradores;
  final String id;
  final bool completo;
  final bool disponible;
  final bool ocupado;
  final VoidCallback eliminar;

  @override
  Widget build(BuildContext context) {
    final estado = completo ? borradores.envio(id)?.estado : null;
    if (estado == EstadoEnvioBorrador.enviando) {
      return const SizedBox.square(
        dimension: 21,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    if (estado == EstadoEnvioBorrador.pendiente ||
        estado == EstadoEnvioBorrador.porConfirmar) {
      final confirmar = estado == EstadoEnvioBorrador.porConfirmar;
      return IconButton(
        tooltip: confirmar ? 'Revisar envío' : 'Pausar envío',
        icon: Icon(
          confirmar ? Icons.warning_amber_outlined : Icons.pause_circle_outline,
        ),
        onPressed: ocupado ? null : () => _volverABorrador(context, confirmar),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (disponible && completo)
          IconButton(
            tooltip: 'Enviar al recuperar internet',
            icon: const Icon(Icons.cloud_upload_outlined),
            onPressed: ocupado
                ? null
                : () => _cambiar(
                    context,
                    () => borradores.programar(id),
                    'Envío programado.',
                  ),
          ),
        IconButton(
          tooltip: 'Eliminar borrador',
          icon: const Icon(Icons.delete_outline),
          onPressed: ocupado ? null : eliminar,
        ),
      ],
    );
  }

  Future<void> _volverABorrador(BuildContext context, bool confirmar) async {
    if (confirmar) {
      final revisado = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirma el registro en el servidor'),
          content: const Text(
            'El primer envío pudo haberse guardado. Revisa la lista de parcelas '
            'o actividades antes de preparar un nuevo envío.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cerrar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Volver a borrador'),
            ),
          ],
        ),
      );
      if (revisado != true || !context.mounted) return;
    }
    await _cambiar(
      context,
      () => borradores.volverABorrador(id),
      'El registro quedó como borrador.',
    );
  }

  Future<void> _cambiar(
    BuildContext context,
    Future<void> Function() cambiar,
    String mensaje,
  ) async {
    try {
      await cambiar();
    } catch (_) {
      mensaje = 'No se pudo cambiar el envío del borrador.';
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(mensaje)));
  }
}
