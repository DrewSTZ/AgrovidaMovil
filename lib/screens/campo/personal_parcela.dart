part of '../app_shell.dart';

extension _PersonalParcela on _AppShellState {
  Future<TerrenoUpdateResult> _agregarPersonal(
    Terreno terreno,
    List<String> trabajadoresPublicIds,
  ) async {
    final usuario = widget.authenticatedUser;
    final repository = widget.parcelaRepository;
    final store = widget.terrenoStore;
    if (!usuario.puedeAdministrarTerrenos ||
        !usuario.tieneParcelaAsignada(terreno.trabajadorPublicId) ||
        repository is! ParcelaAsignacionRepository) {
      return const TerrenoUpdateResult(
        isSuccess: false,
        message: 'Solo un administrador puede agregar personal a la parcela.',
      );
    }

    final resultado = await (repository as ParcelaAsignacionRepository)
        .agregarPersonal(
          workerPublicId: usuario.workerPublicId,
          parcelaPublicId: terreno.parcelaPublicId,
          trabajadoresPublicIds: trabajadoresPublicIds,
        );
    if (!resultado.isSuccess) {
      return TerrenoUpdateResult(
        isSuccess: false,
        message: resultado.message ?? 'No se pudo agregar el personal.',
      );
    }
    if (!mounted ||
        usuario != widget.authenticatedUser ||
        repository != widget.parcelaRepository ||
        store != widget.terrenoStore) {
      return const TerrenoUpdateResult(
        isSuccess: true,
        message: 'Personal agregado. Vuelve a consultar la parcela.',
      );
    }

    await store.refrescar();
    final id = terreno.parcelaPublicId.trim().toLowerCase();
    final equipo = store.terrenos
        .where((parcela) => parcela.parcelaPublicId.trim().toLowerCase() == id)
        .firstOrNull
        ?.trabajadoresAsignados;
    final confirmados = equipo
        ?.map((persona) => persona.publicId.trim().toLowerCase())
        .toSet();
    return TerrenoUpdateResult(
      isSuccess: true,
      message: confirmados?.containsAll(trabajadoresPublicIds) == true
          ? resultado.message ?? 'Personal agregado a la parcela.'
          : 'Personal agregado. Actualiza la parcela para ver el equipo.',
    );
  }
}
