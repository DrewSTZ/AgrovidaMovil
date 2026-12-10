part of '../app_shell.dart';

extension _PublicarEdiciones on _AppShellState {
  Future<TerrenoUpdateResult> _publicarEdicionTerreno(
    Terreno original,
    Terreno editado, {
    required Future<bool> Function(Terreno actual, List<String> campos)
    confirmarConflictos,
  }) async {
    final usuario = widget.authenticatedUser;
    final repositorio = widget.parcelaRepository;
    final store = widget.terrenoStore;
    final parcelaId = original.parcelaPublicId.trim().toLowerCase();
    bool mismaCuenta() =>
        mounted &&
        _puedeAdministrarTerrenos &&
        widget.authenticatedUser.publicId == usuario.publicId &&
        widget.authenticatedUser.workerPublicId == usuario.workerPublicId &&
        widget.parcelaRepository == repositorio &&
        widget.terrenoStore == store;

    if (!mismaCuenta()) {
      return const TerrenoUpdateResult(
        isSuccess: false,
        message: _AppShellState._permisoTerrenosRequerido,
      );
    }
    if (repositorio is! ParcelaSyncRepository) {
      return const TerrenoUpdateResult(
        isSuccess: false,
        message: 'El servicio de parcelas no está disponible.',
      );
    }
    if (parcelaId.isEmpty ||
        parcelaId != editado.parcelaPublicId.trim().toLowerCase()) {
      return const TerrenoUpdateResult(
        isSuccess: false,
        message: 'El borrador debe corresponder a una parcela registrada.',
      );
    }
    if (!_edicionesEnCurso.add(parcelaId)) {
      return const TerrenoUpdateResult(
        isSuccess: false,
        message: 'Ya se está guardando una edición de esta parcela.',
      );
    }

    try {
      final listado = await (repositorio as ParcelaSyncRepository).listar(
        workerPublicId: usuario.workerPublicId,
      );
      if (!mismaCuenta()) {
        return const TerrenoUpdateResult(
          isSuccess: false,
          message: 'La sesión cambió.',
        );
      }
      if (!listado.isSuccess) {
        return TerrenoUpdateResult(
          isSuccess: false,
          message:
              listado.message ??
              'No se pudo consultar la versión actual de la parcela.',
        );
      }

      bool esParcela(Terreno terreno) =>
          terreno.parcelaPublicId.trim().toLowerCase() == parcelaId;
      final actual = listado.parcelas.where(esParcela).firstOrNull;
      final localId = store.terrenos.where(esParcela).firstOrNull?.id;
      if (actual == null || localId == null) {
        return const TerrenoUpdateResult(
          isSuccess: false,
          message:
              'La parcela ya no está disponible para editar desde esta cuenta.',
        );
      }

      final edicion = prepararEdicionTerreno(
        original,
        editado,
        actual.copyWith(id: localId),
      );
      if (edicion.conflictos.isNotEmpty &&
          !await confirmarConflictos(actual, edicion.conflictos)) {
        return const TerrenoUpdateResult(
          isSuccess: false,
          message: 'La versión del servidor se conservó.',
        );
      }
      if (!mismaCuenta()) {
        return const TerrenoUpdateResult(
          isSuccess: false,
          message: 'La sesión cambió.',
        );
      }

      if (edicion.terreno.nombre == actual.nombre &&
          edicion.terreno.descripcion == actual.descripcion) {
        await store.actualizar(edicion.terreno);
        return const TerrenoUpdateResult(
          isSuccess: true,
          message: 'Los datos ya están registrados en el servidor.',
        );
      }
      return await _editarTerreno(edicion.terreno);
    } on Exception {
      return const TerrenoUpdateResult(
        isSuccess: false,
        message: 'No se pudo confirmar la edición con el servidor.',
      );
    } finally {
      _edicionesEnCurso.remove(parcelaId);
    }
  }
}
