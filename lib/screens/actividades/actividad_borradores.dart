// ignore_for_file: invalid_use_of_protected_member

part of '../actividades_page.dart';

extension _ActividadBorradores on _ActividadesPageState {
  Widget _listaBorradores() => ListenableBuilder(
    listenable: widget.borradores!,
    builder: (context, _) {
      final datos = widget.borradores!;
      final parcelaId = widget.parcela?.parcelaPublicId.toLowerCase();
      final borradores = datos.actividades
          .where(
            (borrador) =>
                parcelaId == null ||
                borrador.datos.parcelaId?.toLowerCase() == parcelaId,
          )
          .toList();
      if (datos.error case final error?) return _ActividadAviso(texto: error);
      if (borradores.isEmpty) return const SizedBox.shrink();

      return Card(
        child: ExpansionTile(
          key: PageStorageKey(('borradores-actividades', parcelaId)),
          leading: const Icon(Icons.edit_note_outlined),
          title: Text('Borradores (${borradores.length})'),
          children: [
            for (final borrador in borradores)
              ListTile(
                title: Text(
                  borrador.datos.titulo.isEmpty
                      ? 'Actividad sin título'
                      : borrador.datos.titulo,
                ),
                subtitle: switch (datos.envio(borrador.id)) {
                  final envio? => Text(
                    [envio.estado.etiqueta, ?envio.mensaje].join('\n'),
                  ),
                  null => null,
                },
                onTap: _abriendoFormulario || !datos.editable(borrador.id)
                    ? null
                    : () => _crearActividad(borrador),
                trailing: AccionEnvioBorrador(
                  borradores: datos,
                  id: borrador.id,
                  completo: borrador.datos.completo,
                  disponible: widget.envioBorradoresDisponible,
                  ocupado: _abriendoFormulario,
                  eliminar: () => _descartarBorrador(borrador),
                ),
              ),
          ],
        ),
      );
    },
  );

  Future<void> _crearActividad([BorradorActividad? borrador]) async {
    if (_abriendoFormulario ||
        !widget.usuario.puedeCrearActividades ||
        (borrador != null &&
            widget.borradores?.editable(borrador.id) == false)) {
      return;
    }
    final cargar = widget.cargarCatalogo;
    final borradores = widget.borradores;
    setState(() {
      _abriendoFormulario = true;
      _errorCatalogo = null;
    });

    try {
      ActividadCatalogo? remoto;
      try {
        remoto = await cargar?.call();
      } on Exception {
        // El formulario permite trabajar con las parcelas guardadas.
      }
      if (!mounted) return;
      final puedeRegistrar =
          remoto != null &&
          remoto.parcelas.isNotEmpty &&
          remoto.empleados.isNotEmpty;
      if (!puedeRegistrar && borradores == null) {
        setState(
          () => _errorCatalogo = remoto == null
              ? 'No se pudieron cargar las parcelas y los responsables. Inténtalo de nuevo.'
              : remoto.parcelas.isEmpty
              ? 'Registra una parcela antes de crear una actividad.'
              : 'No hay trabajadores o supervisores disponibles para asignar.',
        );
        return;
      }

      var guardadoLocal = false;
      final resultado = await showActividadFormDialog(
        context,
        catalogo:
            remoto ??
            widget.catalogoLocal?.call() ??
            const ActividadCatalogo(parcelas: [], empleados: []),
        parcelaInicial: widget.parcela?.parcelaPublicId,
        borrador: borrador?.datos,
        puedeRegistrar: puedeRegistrar,
        guardarBorrador: borradores == null
            ? null
            : (datos) async {
                await borradores.guardarActividad(datos, id: borrador?.id);
                guardadoLocal = true;
              },
        guardar: (actividad) async {
          if (borrador != null && borradores != null) {
            await borradores.guardarActividad(
              DatosBorradorActividad(
                parcelaId: actividad.parcelaPublicId,
                responsableId: actividad.responsablePublicId,
                cicloId: actividad.cicloPublicId.isEmpty
                    ? null
                    : actividad.cicloPublicId,
                tipo: actividad.tipo,
                fecha: actividad.fecha,
                prioridad: actividad.prioridad,
                titulo: actividad.titulo,
                descripcion: actividad.descripcion,
              ),
              id: borrador.id,
            );
          }
          final respuesta = await widget.repository.crear(
            workerPublicId: widget.usuario.workerPublicId,
            actividad: actividad,
          );
          if (respuesta.isSuccess && borrador != null && borradores != null) {
            try {
              await borradores.eliminarActividad(borrador.id);
            } catch (_) {
              return const ActividadApiResult(
                isSuccess: true,
                message:
                    'Actividad registrada. Verifica la lista antes de volver a enviar este borrador.',
              );
            }
          }
          return respuesta;
        },
      );
      if (!mounted || resultado == null) return;
      _mostrarConfirmacion(resultado.message);
      if (!guardadoLocal) await _actualizar();
    } on Exception {
      if (mounted) {
        setState(
          () => _errorCatalogo = 'No se pudo abrir el formulario de actividad.',
        );
      }
    } finally {
      if (mounted) setState(() => _abriendoFormulario = false);
    }
  }

  Future<void> _descartarBorrador(BorradorActividad borrador) async {
    if (_abriendoFormulario) return;
    setState(() => _abriendoFormulario = true);
    try {
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Eliminar borrador'),
          content: const Text(
            'Se eliminarán los datos de este borrador del teléfono.',
          ),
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
        await widget.borradores!.eliminarActividad(borrador.id);
      }
    } catch (_) {
      if (mounted) _mostrarConfirmacion('No se pudo eliminar el borrador.');
    } finally {
      if (mounted) setState(() => _abriendoFormulario = false);
    }
  }
}
