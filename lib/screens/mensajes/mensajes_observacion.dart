// ignore_for_file: invalid_use_of_protected_member

part of '../mensajes_page.dart';

extension _MensajesObservacion on _MensajesPageState {
  Future<void> _crearObservacion(GrupoChatParcela grupo) async {
    final login = _cuenta?.publicId;
    final cuenta = _cuentaGrupo;
    if (!widget.authenticatedUser.puedeCrearObservaciones ||
        login == null ||
        cuenta == null ||
        _creandoObservacion) {
      return;
    }
    if (grupo.impedimentoObservacion case final mensaje?) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(mensaje)));
      return;
    }

    setState(() => _creandoObservacion = true);
    try {
      var guardada = false;
      await mostrarFormularioObservacion(
        context,
        parcelaPublicId: grupo.publicId,
        parcelaNombre: grupo.nombre,
        cicloActivoConfirmado: grupo.tieneCicloActivo == true,
        guardar: (observacion) async {
          if (!mounted ||
              _cuenta?.publicId != login ||
              _cuentaGrupo?.publicId != cuenta.publicId) {
            throw ArgumentError('La sesión cambió. Vuelve a abrir Mensajes.');
          }
          if (!widget.authenticatedUser.puedeCrearObservaciones) {
            throw ArgumentError(
              'Solo un supervisor puede crear observaciones.',
            );
          }
          final vigente = _grupos(cuenta, '')
              .where((candidato) => candidato.publicId == grupo.publicId)
              .firstOrNull;
          final destinatarios = vigente?.destinatarios;
          if (vigente == null ||
              destinatarios == null ||
              destinatarios.isEmpty) {
            throw ArgumentError(
              'El grupo de esta parcela ya no está disponible.',
            );
          }
          if (vigente.impedimentoObservacion case final mensaje?) {
            throw ArgumentError(mensaje);
          }
          final repositorio =
              widget.chatParcelasSync?.repositorio(vigente.publicId) ??
              ChatLocalRepository(parcelaPublicId: vigente.publicId);
          await repositorio.guardarObservacion(
            cuentaPublicId: vigente.cuenta.publicId,
            destinatarios: destinatarios,
            observacion: observacion,
          );
          guardada = true;
        },
      );
      if (mounted && _cuenta?.publicId == login && guardada) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Observación guardada en el teléfono.')),
        );
        unawaited(widget.chatParcelasSync?.sincronizar());
      }
    } finally {
      if (mounted) setState(() => _creandoObservacion = false);
    }
  }
}
