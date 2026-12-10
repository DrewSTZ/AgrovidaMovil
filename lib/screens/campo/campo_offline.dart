part of '../app_shell.dart';

extension _CampoOffline on _AppShellState {
  BorradoresCampo _crearBorradores() => BorradoresCampo(
    usuarioId: widget.authenticatedUser.publicId,
    trabajadorId: widget.authenticatedUser.workerPublicId,
  );

  void _configurarEnvioBorradores() {
    _envioBorradores?.dispose();
    _envioBorradores = null;
    final usuario = widget.authenticatedUser;
    final parcelas = widget.parcelaRepository;
    final actividades = _actividades;
    if (parcelas is! ParcelaSyncRepository) return;
    final listado = parcelas as ParcelaSyncRepository;
    final catalogo = parcelas is ParcelaActividadRepository
        ? parcelas as ParcelaActividadRepository
        : null;
    final crearActividad =
        usuario.puedeCrearActividades &&
        actividades != null &&
        catalogo != null;
    if (!usuario.puedeAdministrarTerrenos && !crearActividad) return;
    final estado = WidgetsBinding.instance.lifecycleState;
    _envioBorradores = EnvioBorradoresCampo(
      borradores: _borradores,
      hayServidor: () async {
        final resultado = await listado.listar(
          workerPublicId: usuario.workerPublicId,
        );
        return resultado.isSuccess;
      },
      registrarTerreno: usuario.puedeAdministrarTerrenos
          ? (borrador) async {
              final resultado = await _crearTerreno(
                borrador.terreno,
                trabajadoresPublicIds: [
                  for (final persona in borrador.asignados) persona.publicId,
                ],
                envioAutomatico: true,
              );
              return resultado.isSuccess
                  ? null
                  : _falloEnvio(
                      resultado.message,
                      pendiente: resultado.reintentable,
                      porConfirmar: resultado.confirmacionPendiente,
                    );
            }
          : null,
      registrarActividad: crearActividad
          ? (borrador) => _enviarActividadBorrador(
              borrador,
              catalogo,
              actividades,
              usuario.workerPublicId,
            )
          : null,
    )..activar(estado == null || estado == AppLifecycleState.resumed);
  }

  Future<EnvioBorrador?> _enviarActividadBorrador(
    BorradorActividad borrador,
    ParcelaActividadRepository catalogo,
    ActividadesOffline actividades,
    String trabajadorId,
  ) async {
    ActividadCatalogo opciones;
    try {
      opciones = await catalogo.listarOpcionesActividad(
        workerPublicId: trabajadorId,
      );
    } on Exception {
      return const EnvioBorrador(EstadoEnvioBorrador.pendiente);
    }
    final datos = borrador.datos;
    final parcela = opciones.parcelas
        .where((parcela) => parcela.publicId == datos.parcelaId)
        .firstOrNull;
    final responsable = opciones.empleados
        .where((empleado) => empleado.publicId == datos.responsableId)
        .firstOrNull;
    if (parcela == null ||
        responsable == null ||
        !parcela.admite(responsable)) {
      return const EnvioBorrador(
        EstadoEnvioBorrador.rechazado,
        'Revisa la parcela y el responsable en el formulario.',
      );
    }
    final ciclosActivos =
        parcela.ciclos?.where((ciclo) => ciclo.estado == 'activo').toList() ??
        const <CicloActividad>[];
    final cicloId = datos.cicloId?.trim() ?? '';
    final CicloActividad? ciclo;
    if (cicloId.isNotEmpty) {
      ciclo = ciclosActivos
          .where((ciclo) => ciclo.publicId == cicloId)
          .firstOrNull;
    } else {
      ciclo = ciclosActivos.length == 1 ? ciclosActivos.single : null;
    }
    if (ciclo == null) {
      return const EnvioBorrador(
        EstadoEnvioBorrador.rechazado,
        'Selecciona un ciclo activo para volver a programar la actividad.',
      );
    }
    final resultado = await actividades.crear(
      workerPublicId: trabajadorId,
      actividad: datos.paraRegistrar(cicloConfirmado: ciclo.publicId),
    );
    if (resultado.isSuccess) {
      unawaited(actividades.sincronizar());
      return null;
    }
    return _falloEnvio(
      resultado.message,
      pendiente: resultado.reintentable,
      porConfirmar: resultado.confirmacionPendiente,
    );
  }

  EnvioBorrador _falloEnvio(
    String mensaje, {
    required bool pendiente,
    required bool porConfirmar,
  }) {
    if (porConfirmar) return EnvioBorrador.interrumpido;
    return EnvioBorrador(
      pendiente ? EstadoEnvioBorrador.pendiente : EstadoEnvioBorrador.rechazado,
      mensaje,
    );
  }

  Future<void> _guardarBorradorTerreno(TerrenoFormResult formulario) {
    if (!_puedeAdministrarTerrenos) {
      throw StateError(_AppShellState._permisoTerrenosRequerido);
    }
    return _borradores.guardarTerreno(
      terreno: formulario.terreno,
      asignados: formulario.asignados,
    );
  }

  void _abrirBorradoresTerrenos() {
    if (!_puedeAdministrarTerrenos) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BorradoresTerrenosPage(
          borradores: _borradores,
          envioDisponible: _envioBorradores?.registrarTerreno != null,
          publicarEdicion: _publicarEdicionTerreno,
          registrar: (terreno, {required trabajadoresPublicIds}) {
            if (widget.parcelaRepository == null) {
              return Future.value(
                const TerrenoCreationResult(
                  isSuccess: false,
                  message: 'El servicio de parcelas no está disponible.',
                ),
              );
            }
            return _crearTerreno(
              terreno,
              trabajadoresPublicIds: trabajadoresPublicIds,
            );
          },
          cargarAsignables: _cargarAsignables,
          propietariosExistentes: widget.terrenoStore.terrenos
              .map((terreno) => terreno.propietario)
              .toList(),
        ),
      ),
    );
  }

  ActividadCatalogo _catalogoActividadesLocal() {
    final parcelas = <ParcelaActividad>[];
    final empleados = <String, TrabajadorAsignable>{};
    for (final terreno in widget.terrenoStore.terrenos) {
      if (terreno.parcelaPublicId.isEmpty) continue;
      final responsables = <String>{};
      for (final cuenta in terreno.trabajadoresAsignados ?? []) {
        final id = cuenta.publicId.toLowerCase();
        if (id.isEmpty ||
            (cuenta.rol != 'Trabajador' && cuenta.rol != 'Supervisor')) {
          continue;
        }
        responsables.add(id);
        empleados[id] = TrabajadorAsignable(
          publicId: id,
          nombre: cuenta.nombre,
          correo: '',
          rol: cuenta.rol,
        );
      }
      parcelas.add(
        ParcelaActividad(
          publicId: terreno.parcelaPublicId,
          nombre: terreno.nombre,
          responsablesPublicIds: responsables,
        ),
      );
    }
    return ActividadCatalogo(
      parcelas: parcelas,
      empleados: empleados.values.toList(),
    );
  }
}
