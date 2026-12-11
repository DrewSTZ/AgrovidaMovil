import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';

import '../data/actividad_repository.dart';
import '../data/auth_repository.dart';
import '../data/diagnostico_repository.dart';
import '../data/parcela_repository.dart';
import '../models/actividad_catalogo.dart';
import '../models/borradores_campo.dart';
import '../models/terreno.dart';
import '../models/trabajador_asignable.dart';
import '../state/actividades_offline.dart';
import '../state/borradores_campo.dart';
import '../state/chat_parcelas_sync.dart';
import '../state/diagnosticos_offline.dart';
import '../state/envio_borradores_campo.dart';
import '../state/terreno_creation.dart';
import '../state/terreno_store.dart';
import '../theme/agrovida_motion.dart';
import '../widgets/app_section_header.dart';
import '../widgets/terreno_form_dialog.dart';
import 'actividades_page.dart';
import 'cuenta_page.dart';
import 'diagnostico_page.dart';
import 'inicio_page.dart';
import 'mapa_page.dart';
import 'mensajes_page.dart';
import 'pendientes_cuenta.dart';
import 'terrenos/borradores_terrenos_page.dart';
import 'terrenos_page.dart';

part 'campo/campo_offline.dart';
part 'campo/edicion_parcela.dart';
part 'campo/personal_parcela.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.terrenoStore,
    required this.ownsStore,
    required this.authenticatedUser,
    required this.onLogout,
    this.parcelaRepository,
    this.actividadApiRepository,
    this.diagnosticoApiRepository,
    this.mapTileProviderFactory,
  });

  final TerrenoStore terrenoStore;
  final bool ownsStore;
  final AuthenticatedUser authenticatedUser;
  final Future<void> Function() onLogout;
  final ParcelaRepository? parcelaRepository;
  final ActividadApiRepository? actividadApiRepository;
  final DiagnosticoApiRepository? diagnosticoApiRepository;
  final TileProvider Function()? mapTileProviderFactory;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  static const _systemUiStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.light,
    statusBarIconBrightness: Brightness.dark,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );

  int _selectedIndex = 0;
  Terreno? _terrenoParaMapa;
  bool _iniciarDelimitacionMapa = false;
  late ChatParcelasSync _chatParcelas;
  ActividadesOffline? _actividades;
  DiagnosticosOffline? _diagnosticos;
  late BorradoresCampo _borradores;
  EnvioBorradoresCampo? _envioBorradores;
  final _edicionesEnCurso = <String>{};

  static const _permisoTerrenosRequerido =
      'Solo un administrador con sesión válida puede modificar terrenos.';

  bool get _puedeAdministrarTerrenos =>
      widget.authenticatedUser.puedeAdministrarTerrenos;

  CargarTrabajadoresAsignables? get _cargarAsignables {
    final repository = widget.parcelaRepository;
    if (!_puedeAdministrarTerrenos ||
        repository is! ParcelaAsignacionRepository) {
      return null;
    }
    final asignacion = repository as ParcelaAsignacionRepository;
    final workerId = widget.authenticatedUser.workerPublicId.trim();
    return () => asignacion.listarAsignables(workerPublicId: workerId);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chatParcelas = _crearChatParcelas();
    _actividades = _crearActividades();
    _diagnosticos = _crearDiagnosticos();
    _borradores = _crearBorradores();
    _configurarEnvioBorradores();
    _configurarParcelas();
  }

  ChatParcelasSync _crearChatParcelas() =>
      ChatParcelasSync(
        usuario: widget.authenticatedUser,
        terrenos: () => widget.terrenoStore.terrenos,
      )..activar(
        WidgetsBinding.instance.lifecycleState == null ||
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
      );

  ActividadesOffline? _crearActividades() {
    final remoto = widget.actividadApiRepository;
    if (remoto == null) return null;
    final estado = WidgetsBinding.instance.lifecycleState;
    return ActividadesOffline(usuario: widget.authenticatedUser, remoto: remoto)
      ..activar(estado == null || estado == AppLifecycleState.resumed);
  }

  DiagnosticosOffline? _crearDiagnosticos() {
    final remoto = widget.diagnosticoApiRepository;
    if (remoto == null) return null;
    final estado = WidgetsBinding.instance.lifecycleState;
    return DiagnosticosOffline(
      usuario: widget.authenticatedUser,
      remoto: remoto,
    )..activar(estado == null || estado == AppLifecycleState.resumed);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _chatParcelas.activar(state == AppLifecycleState.resumed);
    _actividades?.activar(state == AppLifecycleState.resumed);
    _diagnosticos?.activar(state == AppLifecycleState.resumed);
    _envioBorradores?.activar(state == AppLifecycleState.resumed);
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final cambioTrabajador =
        oldWidget.authenticatedUser.workerPublicId !=
            widget.authenticatedUser.workerPublicId ||
        oldWidget.authenticatedUser.esAdministrador !=
            widget.authenticatedUser.esAdministrador;
    if (cambioTrabajador ||
        oldWidget.authenticatedUser.publicId !=
            widget.authenticatedUser.publicId) {
      _borradores.dispose();
      _borradores = _crearBorradores();
    }
    if (cambioTrabajador ||
        oldWidget.authenticatedUser.publicId !=
            widget.authenticatedUser.publicId ||
        oldWidget.authenticatedUser.accessToken !=
            widget.authenticatedUser.accessToken ||
        oldWidget.authenticatedUser.puedeCrearObservaciones !=
            widget.authenticatedUser.puedeCrearObservaciones) {
      _chatParcelas.dispose();
      _chatParcelas = _crearChatParcelas();
    }
    if (cambioTrabajador ||
        oldWidget.authenticatedUser.publicId !=
            widget.authenticatedUser.publicId ||
        oldWidget.authenticatedUser.role != widget.authenticatedUser.role ||
        oldWidget.actividadApiRepository != widget.actividadApiRepository) {
      _actividades?.dispose();
      _actividades = _crearActividades();
    }
    if (oldWidget.authenticatedUser != widget.authenticatedUser ||
        oldWidget.parcelaRepository != widget.parcelaRepository ||
        oldWidget.actividadApiRepository != widget.actividadApiRepository) {
      _configurarEnvioBorradores();
    }
    if (cambioTrabajador ||
        oldWidget.authenticatedUser.publicId !=
            widget.authenticatedUser.publicId ||
        oldWidget.diagnosticoApiRepository != widget.diagnosticoApiRepository) {
      _diagnosticos?.dispose();
      _diagnosticos = _crearDiagnosticos();
    }
    if (cambioTrabajador) _terrenoParaMapa = null;
    if (cambioTrabajador || !_puedeAdministrarTerrenos) {
      _iniciarDelimitacionMapa = false;
    }
    if (cambioTrabajador ||
        oldWidget.terrenoStore != widget.terrenoStore ||
        oldWidget.parcelaRepository != widget.parcelaRepository) {
      _configurarParcelas();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _chatParcelas.dispose();
    _actividades?.dispose();
    _diagnosticos?.dispose();
    _envioBorradores?.dispose();
    _borradores.dispose();
    if (widget.ownsStore) widget.terrenoStore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = widget.parcelaRepository;
    final cargarAsignables = _cargarAsignables;
    final agregarPersonal = cargarAsignables == null ? null : _agregarPersonal;
    final page = switch (_selectedIndex) {
      0 => InicioPage(
        terrenoStore: widget.terrenoStore,
        onOpenSection: _selectSection,
        authenticatedUser: widget.authenticatedUser,
        onLogout: widget.onLogout,
        onOpenAccount: _openAccount,
        actividades: _actividades,
        diagnosticos: _diagnosticos,
        onOpenActivities: widget.actividadApiRepository == null
            ? null
            : () => _openActivities(),
      ),
      1 => TerrenosPage(
        terrenoStore: widget.terrenoStore,
        authenticatedUser: widget.authenticatedUser,
        onShowOnMap: _showTerrenoOnMap,
        onStartDelimitation: _puedeAdministrarTerrenos
            ? _startTerrainDelimitation
            : null,
        onOpenAccount: _openAccount,
        borradores: _borradores,
        onOpenDrafts: _abrirBorradoresTerrenos,
        onUpdateTerreno: _editarTerreno,
        publicarEdicion: _publicarEdicionTerreno,
        onDeleteTerreno: _eliminarTerreno,
        cargarAsignables: cargarAsignables,
        onAgregarPersonal: agregarPersonal,
        onOpenActivities: widget.actividadApiRepository == null
            ? null
            : _openActivities,
      ),
      2 => MapaPage(
        terrenoStore: widget.terrenoStore,
        terrenoInicial: _terrenoParaMapa,
        authenticatedUser: widget.authenticatedUser,
        onOpenActivities: widget.actividadApiRepository == null
            ? null
            : _openActivities,
        onOpenTerrains: () => _selectSection(1),
        tileProviderFactory: widget.mapTileProviderFactory,
        iniciarDelimitacion: _iniciarDelimitacionMapa,
        onCreateTerreno: _crearTerreno,
        guardarBorrador: _puedeAdministrarTerrenos
            ? _guardarBorradorTerreno
            : null,
        cargarAsignables: cargarAsignables,
        onAgregarPersonal: agregarPersonal,
        onUpdateTerreno: _editarTerreno,
      ),
      3 => DiagnosticoPage(
        authenticatedUser: widget.authenticatedUser,
        terrenoStore: widget.terrenoStore,
        apiRepository: _diagnosticos,
        onOpenAccount: _openAccount,
      ),
      _ => MensajesPage(
        authenticatedUser: widget.authenticatedUser,
        onOpenAccount: _openAccount,
        terrenoStore: widget.terrenoStore,
        chatParcelasSync: _chatParcelas,
        onActualizarContactos: repository is ContactosChatSyncRepository
            ? () => (repository as ContactosChatSyncRepository)
                  .actualizarContactos(widget.authenticatedUser)
            : null,
      ),
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _systemUiStyle,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([
              _borradores,
              _actividades,
              _diagnosticos,
            ]),
            child: AnimatedSwitcher(
              duration: AgroVidaMotion.duration(context, AgroVidaMotion.state),
              reverseDuration: AgroVidaMotion.duration(
                context,
                AgroVidaMotion.state,
              ),
              switchInCurve: AgroVidaMotion.curve,
              switchOutCurve: Curves.easeOut,
              transitionBuilder: AgroVidaMotion.reveal,
              child: KeyedSubtree(key: ValueKey(_selectedIndex), child: page),
            ),
            builder: (context, child) => AgroVidaWorkspaceStatus(
              pendientes: _totalPendientes,
              onOpenOffline: _openOffline,
              child: child!,
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          child: NavigationBar(
            maintainBottomViewPadding: true,
            selectedIndex: _selectedIndex,
            onDestinationSelected: _selectSection,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Icon(Icons.layers_outlined),
                selectedIcon: Icon(Icons.layers_rounded),
                label: 'Terrenos',
              ),
              NavigationDestination(
                icon: Icon(Icons.map_outlined),
                selectedIcon: Icon(Icons.map_rounded),
                label: 'Mapa',
              ),
              NavigationDestination(
                icon: Icon(Icons.document_scanner_outlined),
                selectedIcon: Icon(Icons.document_scanner_rounded),
                label: 'Diagnóstico',
              ),
              NavigationDestination(
                icon: Icon(Icons.chat_bubble_outline_rounded),
                selectedIcon: Icon(Icons.chat_bubble_rounded),
                label: 'Mensajes',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openActivities([Terreno? parcela]) {
    final repository = _actividades;
    if (repository == null) return;
    final usuario = widget.authenticatedUser;
    final parcelas = widget.parcelaRepository;
    final catalogo = parcelas is ParcelaActividadRepository
        ? parcelas as ParcelaActividadRepository
        : null;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ActividadesPage(
          usuario: usuario,
          repository: repository,
          parcela: parcela,
          borradores: usuario.puedeCrearActividades ? _borradores : null,
          envioBorradoresDisponible:
              _envioBorradores?.registrarActividad != null,
          catalogoLocal: _catalogoActividadesLocal,
          cargarCatalogo: catalogo == null || !usuario.puedeCrearActividades
              ? null
              : () => catalogo.listarOpcionesActividad(
                  workerPublicId: usuario.workerPublicId,
                ),
        ),
      ),
    );
  }

  void _selectSection(int index) {
    setState(() {
      _selectedIndex = index;
      _terrenoParaMapa = null;
      _iniciarDelimitacionMapa = false;
    });
  }

  void _configurarParcelas() {
    final repository = widget.parcelaRepository;
    unawaited(
      widget.terrenoStore.configurarTrabajador(
        workerPublicId: widget.authenticatedUser.workerPublicId,
        esAdministrador: widget.authenticatedUser.esAdministrador,
        remoteRepository: repository is ParcelaSyncRepository
            ? repository as ParcelaSyncRepository
            : null,
      ),
    );
  }

  void _showTerrenoOnMap(Terreno terreno) {
    setState(() {
      _terrenoParaMapa = terreno;
      _iniciarDelimitacionMapa = false;
      _selectedIndex = 2;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Mostrando “${terreno.nombre}” en el mapa.')),
      );
  }

  void _startTerrainDelimitation() {
    if (!_puedeAdministrarTerrenos) return;
    setState(() {
      _terrenoParaMapa = null;
      _iniciarDelimitacionMapa = true;
      _selectedIndex = 2;
    });
  }

  void _openAccount() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => CuentaPage(
          user: widget.authenticatedUser,
          terrenoStore: widget.terrenoStore,
          onOpenSection: _selectSection,
          onLogout: widget.onLogout,
          pendientes: ListenableBuilder(
            listenable: Listenable.merge([
              _borradores,
              _actividades,
              _diagnosticos,
            ]),
            builder: (context, _) => PendientesCuenta(
              cantidad: _totalPendientes,
              onOpen: _openOffline,
            ),
          ),
        ),
      ),
    );
  }

  int get _totalPendientes =>
      (_actividades?.cantidadPendientes ?? 0) +
      (_diagnosticos?.cantidadPendientes ?? 0) +
      (_puedeAdministrarTerrenos
          ? _borradores.terrenos.length + _borradores.actividades.length
          : 0);

  void _openOffline() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TrabajoSinInternetPage(
          terrenoStore: widget.terrenoStore,
          borradores: _puedeAdministrarTerrenos ? _borradores : null,
          actividades: _actividades,
          diagnosticos: _diagnosticos,
          envioBorradores: _envioBorradores,
          onOpenTerrainDrafts: _abrirBorradoresTerrenos,
          onOpenActivities: _openActivities,
        ),
      ),
    );
  }

  Future<TerrenoCreationResult> _crearTerreno(
    Terreno terreno, {
    required List<String> trabajadoresPublicIds,
    bool envioAutomatico = false,
  }) async {
    if (!_puedeAdministrarTerrenos) {
      return const TerrenoCreationResult(
        isSuccess: false,
        message: _permisoTerrenosRequerido,
      );
    }
    final workerPublicId = widget.authenticatedUser.workerPublicId.trim();
    final terrenoConAutor = terreno.copyWith(
      trabajadorPublicId: workerPublicId,
    );
    final store = widget.terrenoStore;
    final parcelas = widget.parcelaRepository;
    if (parcelas == null) {
      if (trabajadoresPublicIds.isNotEmpty) {
        return const TerrenoCreationResult(
          isSuccess: false,
          message:
              'Se necesita conexión con el servidor para asignar la parcela.',
        );
      }
      await widget.terrenoStore.crear(terrenoConAutor);
      return const TerrenoCreationResult(
        isSuccess: true,
        message: 'Terreno guardado en el teléfono.',
      );
    }

    final remoteResult = await parcelas.crear(
      workerPublicId: workerPublicId,
      terreno: terrenoConAutor,
      trabajadoresPublicIds: trabajadoresPublicIds,
    );
    if (!remoteResult.isSuccess ||
        (envioAutomatico && remoteResult.confirmacionPendiente)) {
      return TerrenoCreationResult(
        isSuccess: false,
        message: remoteResult.message ?? 'No se pudo registrar la parcela.',
        reintentable: remoteResult.reintentable,
        confirmacionPendiente: remoteResult.confirmacionPendiente,
      );
    }

    try {
      if (!mounted ||
          widget.authenticatedUser.workerPublicId.trim() != workerPublicId ||
          widget.terrenoStore != store) {
        return const TerrenoCreationResult(
          isSuccess: true,
          message: 'Parcela registrada correctamente.',
        );
      }
      await store.crear(
        terrenoConAutor.copyWith(parcelaPublicId: remoteResult.parcelaPublicId),
      );
      if (remoteResult.parcelaPublicId.isEmpty) {
        return const TerrenoCreationResult(
          isSuccess: true,
          message:
              'La parcela se registró, pero el servidor no devolvió parcela_public_id. No podrá eliminarse desde la app todavía.',
        );
      }
      return TerrenoCreationResult(
        isSuccess: true,
        message: remoteResult.message ?? 'Parcela registrada correctamente.',
      );
    } catch (_) {
      return const TerrenoCreationResult(
        isSuccess: true,
        message:
            'La parcela se registró en el servidor, pero no se pudo guardar la copia del teléfono.',
      );
    }
  }

  Future<TerrenoDeletionResult> _eliminarTerreno(Terreno terreno) async {
    if (!_puedeAdministrarTerrenos) {
      return const TerrenoDeletionResult(
        isSuccess: false,
        message: _permisoTerrenosRequerido,
      );
    }
    final localId = terreno.id;
    if (localId == null) {
      return const TerrenoDeletionResult(
        isSuccess: false,
        message: 'No se encontró el identificador local de la parcela.',
      );
    }

    final parcelas = widget.parcelaRepository;
    if (parcelas == null) {
      await widget.terrenoStore.eliminar(localId);
      return const TerrenoDeletionResult(
        isSuccess: true,
        message: 'Terreno eliminado.',
      );
    }

    final workerPublicId = widget.authenticatedUser.workerPublicId.trim();
    if (terreno.parcelaPublicId.isEmpty) {
      return const TerrenoDeletionResult(
        isSuccess: false,
        message:
            'Esta parcela fue guardada antes de recibir su identificador del servidor. No se puede eliminar desde la app todavía.',
      );
    }

    final remoteResult = await parcelas.eliminar(
      workerPublicId: workerPublicId,
      parcelaPublicId: terreno.parcelaPublicId,
    );
    if (!remoteResult.isSuccess) {
      return TerrenoDeletionResult(
        isSuccess: false,
        message: remoteResult.message ?? 'No se pudo eliminar la parcela.',
      );
    }

    try {
      await widget.terrenoStore.eliminar(localId);
      return TerrenoDeletionResult(
        isSuccess: true,
        message: remoteResult.message ?? 'Parcela eliminada correctamente.',
      );
    } catch (_) {
      return const TerrenoDeletionResult(
        isSuccess: true,
        message:
            'La parcela se eliminó del servidor, pero no se pudo borrar la copia del teléfono.',
      );
    }
  }

  Future<TerrenoUpdateResult> _editarTerreno(Terreno terreno) async {
    if (!_puedeAdministrarTerrenos) {
      return const TerrenoUpdateResult(
        isSuccess: false,
        message: _permisoTerrenosRequerido,
      );
    }
    final localId = terreno.id;
    if (localId == null) {
      return const TerrenoUpdateResult(
        isSuccess: false,
        message: 'No se encontró el identificador local de la parcela.',
      );
    }

    final parcelas = widget.parcelaRepository;
    if (parcelas == null) {
      await widget.terrenoStore.actualizar(terreno);
      return const TerrenoUpdateResult(
        isSuccess: true,
        message: 'Terreno actualizado.',
      );
    }

    final workerPublicId = widget.authenticatedUser.workerPublicId.trim();
    if (terreno.parcelaPublicId.isEmpty) {
      return const TerrenoUpdateResult(
        isSuccess: false,
        message:
            'Esta parcela fue guardada antes de recibir su identificador del servidor. No se puede editar desde la app todavía.',
      );
    }

    final remoteResult = await parcelas.editar(
      workerPublicId: workerPublicId,
      parcelaPublicId: terreno.parcelaPublicId,
      terreno: terreno,
    );
    if (!remoteResult.isSuccess) {
      return TerrenoUpdateResult(
        isSuccess: false,
        message: remoteResult.message ?? 'No se pudo actualizar la parcela.',
      );
    }

    try {
      await widget.terrenoStore.actualizar(terreno);
      return TerrenoUpdateResult(
        isSuccess: true,
        message: remoteResult.message ?? 'Parcela actualizada correctamente.',
      );
    } catch (_) {
      return const TerrenoUpdateResult(
        isSuccess: true,
        message:
            'La parcela se actualizó en el servidor, pero no se pudo actualizar la copia del teléfono.',
      );
    }
  }
}
