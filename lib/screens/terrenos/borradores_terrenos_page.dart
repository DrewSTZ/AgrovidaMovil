import 'package:flutter/material.dart';

import '../../models/borradores_campo.dart';
import '../../models/trabajador_asignable.dart';
import '../../state/borradores_campo.dart';
import '../../state/terreno_creation.dart';
import '../../widgets/accion_envio_borrador.dart';
import '../../widgets/parcel_shape_thumbnail.dart';
import '../../widgets/terreno_form_dialog.dart';
import 'edicion_parcela_dialog.dart';

class BorradoresTerrenosPage extends StatefulWidget {
  const BorradoresTerrenosPage({
    super.key,
    required this.borradores,
    required this.registrar,
    required this.publicarEdicion,
    this.cargarAsignables,
    this.propietariosExistentes = const [],
    this.envioDisponible = false,
  });

  final BorradoresCampo borradores;
  final TerrenoCreator registrar;
  final PublicarEdicionTerreno publicarEdicion;
  final CargarTrabajadoresAsignables? cargarAsignables;
  final List<String> propietariosExistentes;
  final bool envioDisponible;

  @override
  State<BorradoresTerrenosPage> createState() => _BorradoresTerrenosPageState();
}

class _BorradoresTerrenosPageState extends State<BorradoresTerrenosPage> {
  bool _ocupado = false;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_ocupado,
    child: Scaffold(
      appBar: AppBar(title: const Text('Borradores de terrenos')),
      body: ListenableBuilder(
        listenable: widget.borradores,
        builder: (context, _) {
          final borradores = widget.borradores;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (borradores.error case final error?)
                ListTile(title: Text(error))
              else if (borradores.cargando)
                const LinearProgressIndicator()
              else if (borradores.terrenos.isEmpty)
                const ListTile(
                  title: Text('Todavía no hay borradores de terrenos.'),
                ),
              for (final borrador in borradores.terrenos)
                Card(
                  child: ListTile(
                    leading: ParcelShapeThumbnail(
                      points: borrador.terreno.limite,
                      size: 42,
                    ),
                    title: Text(
                      borrador.terreno.nombre.isEmpty
                          ? 'Terreno sin nombre'
                          : borrador.terreno.nombre,
                    ),
                    subtitle: Text(
                      [
                        borrador.esEdicion
                            ? 'Edición de ${borrador.original!.nombre}'
                            : '${borrador.terreno.limite.length} puntos de contorno',
                        if ((borrador.esEdicion
                                ? null
                                : borradores.envio(borrador.id))
                            case final envio?) ...[
                          envio.estado.etiqueta,
                          ?envio.mensaje,
                        ],
                      ].join('\n'),
                    ),
                    trailing: AccionEnvioBorrador(
                      borradores: borradores,
                      id: borrador.id,
                      completo: borrador.completo,
                      disponible: widget.envioDisponible,
                      ocupado: _ocupado,
                      eliminar: () => _descartar(borrador),
                    ),
                    onTap:
                        _ocupado ||
                            (!borrador.esEdicion &&
                                !borradores.editable(borrador.id))
                        ? null
                        : () => _abrir(borrador),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );

  Future<void> _abrir(BorradorTerreno borrador) async {
    if (_ocupado ||
        (!borrador.esEdicion && !widget.borradores.editable(borrador.id))) {
      return;
    }
    setState(() => _ocupado = true);
    Future<void> guardar(TerrenoFormResult formulario) =>
        widget.borradores.guardarTerreno(
          id: borrador.id,
          terreno: formulario.terreno,
          asignados: formulario.asignados,
        );

    try {
      if (borrador.original case final original?) {
        await mostrarEdicionParcela(
          context,
          terreno: original,
          borradores: widget.borradores,
          publicar: widget.publicarEdicion,
        );
        return;
      }
      final formulario = await showTerrenoFormDialog(
        context,
        borrador: borrador,
        propietariosExistentes: widget.propietariosExistentes,
        cargarAsignables: widget.cargarAsignables,
        guardarBorrador: guardar,
      );
      if (!mounted || formulario == null) return;
      if (formulario.esBorrador) {
        _avisar('Borrador actualizado.');
        return;
      }

      await guardar(formulario);
      if (!mounted) return;
      final resultado = await widget.registrar(
        formulario.terreno,
        trabajadoresPublicIds: formulario.trabajadoresPublicIds,
      );
      if (resultado.isSuccess) {
        try {
          await widget.borradores.eliminarTerreno(borrador.id);
        } catch (_) {
          _avisar(
            'La parcela se registró. Verifica el terreno antes de volver a enviar este borrador.',
          );
          return;
        }
      }
      _avisar(
        resultado.isSuccess
            ? resultado.message
            : '${resultado.message} El borrador sigue guardado.',
      );
    } catch (_) {
      _avisar('No se pudo preparar el registro. El borrador sigue guardado.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _descartar(BorradorTerreno borrador) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Eliminar borrador'),
          content: const Text('Se eliminará este borrador del teléfono.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Eliminar'),
            ),
          ],
        ),
      );
      if (confirmado == true) {
        await widget.borradores.eliminarTerreno(borrador.id);
      }
    } catch (_) {
      _avisar('No se pudo eliminar el borrador.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _avisar(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(mensaje)));
  }
}
