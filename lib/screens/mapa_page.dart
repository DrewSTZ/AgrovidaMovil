import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/auth_repository.dart';
import '../models/terreno.dart';
import '../models/trabajador_asignable.dart';
import '../state/terreno_creation.dart';
import '../state/terreno_store.dart';
import '../theme/agrovida_motion.dart';
import '../theme/agrovida_theme.dart';
import '../widgets/agrovida_badge.dart';
import '../widgets/app_section_header.dart';
import '../widgets/lote_editor_panel.dart';
import '../widgets/mapa_referencias_satelitales.dart';
import '../widgets/parcel_shape_thumbnail.dart';
import '../widgets/terreno_form_dialog.dart';
import 'mapa/mapa_base_local.dart';
import 'terreno_detalle_page.dart';

part 'mapa/mapa_selection.dart';
part 'mapa/mapa_panels.dart';
part 'mapa/mapa_controls.dart';
part 'mapa/mapa_actions.dart';
part 'mapa/mapa_capas.dart';

enum _MapScope { mias, todas }

class MapaPage extends StatefulWidget {
  const MapaPage({
    super.key,
    required this.terrenoStore,
    this.terrenoInicial,
    this.tileProviderFactory,
    this.onCreateTerreno,
    this.guardarBorrador,
    this.cargarAsignables,
    this.onAgregarPersonal,
    this.onUpdateTerreno,
    this.authenticatedUser,
    this.onOpenActivities,
    this.onOpenTerrains,
    this.iniciarDelimitacion = false,
  });

  final TerrenoStore terrenoStore;
  final Terreno? terrenoInicial;
  // Cada capa necesita su propio proveedor para cerrar sus conexiones al salir.
  // La fábrica también permite comprobar el mapa sin peticiones de red.
  final TileProvider Function()? tileProviderFactory;
  final TerrenoCreator? onCreateTerreno;
  final GuardarBorradorTerreno? guardarBorrador;
  final CargarTrabajadoresAsignables? cargarAsignables;
  final AgregarPersonalTerreno? onAgregarPersonal;
  final TerrenoUpdater? onUpdateTerreno;
  final AuthenticatedUser? authenticatedUser;
  final ValueChanged<Terreno>? onOpenActivities;
  final VoidCallback? onOpenTerrains;
  final bool iniciarDelimitacion;

  @override
  State<MapaPage> createState() => _MapaPageState();
}

class _MapaPageState extends State<MapaPage> {
  static const _guatemala = LatLng(14.6349, -90.5069);
  static const _zoomMaximo = 19.0;

  // En varias zonas rurales Esri deja de tener imágenes antes del nivel 19.
  // Reutilizar el nivel 18 evita solicitar los mosaicos grises de error.
  static const _zoomNativoMapaSatelital = 18;

  static const _colorTerreno = Color(0xFF14452F);
  static const _colorTerrenoSeleccionado = Color(0xFF1E7B4B);
  static const _colorBorrador = Color(0xFF1E7B4B);

  final _mapController = MapController();
  final _reinicioTiles = StreamController<void>.broadcast();
  final List<LatLng> _bordeBorrador = [];
  late final LatLng _centroInicial;
  late LatLng _centroMapa;
  MapaBaseLocal? _mapaLocal;
  bool _cargandoMapaLocal = false;
  Timer? _temporizadorErrorMapa;
  LatLng? _ubicacionActual;
  double? _precisionUbicacionMetros;
  Terreno? _terrenoSeleccionado;
  bool _dibujandoBorde = false;
  bool _guardandoBorde = false;
  _MapScope _mapScope = _MapScope.todas;
  bool _sateliteActivo = false;
  bool _mostrarErrorMapa = false;
  bool _actualizacionErrorPendiente = false;
  int _erroresDeTiles = 0;

  bool get _puedeAdministrar =>
      widget.authenticatedUser?.puedeAdministrarTerrenos ?? false;
  bool get _hayCoberturaLocal => _mapaLocal?.cubre(_centroMapa) ?? false;
  bool get _usarMapaLocal => !_sateliteActivo && _hayCoberturaLocal;

  @override
  void initState() {
    super.initState();
    _terrenoSeleccionado = widget.terrenoInicial;
    _dibujandoBorde = _puedeAdministrar && widget.iniciarDelimitacion;
    final terreno = widget.terrenoInicial;
    _centroInicial = terreno == null
        ? _guatemala
        : LatLng(terreno.latitud, terreno.longitud);
    _centroMapa = _centroInicial;
    if (widget.tileProviderFactory == null) {
      _cargandoMapaLocal = true;
      unawaited(_prepararMapaLocal());
    }
  }

  Future<void> _prepararMapaLocal() async {
    try {
      final mapa = await MapaBaseLocal.cargar();
      if (!mounted) {
        mapa.dispose();
        return;
      }
      setState(() {
        _mapaLocal = mapa;
        _cargandoMapaLocal = false;
      });
    } catch (error) {
      debugPrint('No se pudo abrir el mapa local: $error');
      if (mounted) setState(() => _cargandoMapaLocal = false);
    }
  }

  void _actualizarCentroMapa(MapCamera camera, bool _) {
    final usabaMapaLocal = _usarMapaLocal;
    _centroMapa = camera.center;
    if (usabaMapaLocal == _usarMapaLocal) return;

    // El primer ajuste de cámara puede ocurrir durante el montaje del mapa.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _temporizadorErrorMapa?.cancel();
      setState(() {
        _erroresDeTiles = 0;
        _mostrarErrorMapa = false;
      });
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didUpdateWidget(covariant MapaPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final cambioTrabajador =
        oldWidget.authenticatedUser?.workerPublicId !=
            widget.authenticatedUser?.workerPublicId ||
        oldWidget.authenticatedUser?.esAdministrador !=
            widget.authenticatedUser?.esAdministrador;
    if (cambioTrabajador) _terrenoSeleccionado = null;
    if (cambioTrabajador || !_puedeAdministrar) {
      _dibujandoBorde = false;
      _bordeBorrador.clear();
    }
  }

  @override
  void dispose() {
    _temporizadorErrorMapa?.cancel();
    _reinicioTiles.close();
    _mapaLocal?.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: AnimatedBuilder(
        animation: widget.terrenoStore,
        builder: (context, _) {
          final terrenos = widget.terrenoStore.terrenos;
          final terrenosVisibles = !_puedeAdministrar
              ? terrenos
                    .where(
                      (terreno) => terreno.visiblePara(
                        widget.authenticatedUser?.workerPublicId ?? '',
                        esAdministrador: false,
                      ),
                    )
                    .toList(growable: false)
              : _mapScope == _MapScope.mias
              ? terrenos.where(_esTerrenoPropio).toList(growable: false)
              : terrenos;
          final terrenoSeleccionado = _terrenoVigente(terrenosVisibles);
          return Stack(
            children: [
              RepaintBoundary(
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _centroInicial,
                      initialZoom: widget.terrenoInicial == null ? 7 : 16,
                      initialCameraFit: _ajusteInicialDelTerreno(),
                      minZoom: 5,
                      maxZoom: _sateliteActivo
                          ? _zoomNativoMapaSatelital.toDouble()
                          : _zoomMaximo,
                      onPositionChanged: _actualizarCentroMapa,
                      onTap: (_, point) {
                        if (_dibujandoBorde) {
                          _agregarPuntoAlBorde(point);
                        } else if (_terrenoSeleccionado != null) {
                          setState(() => _terrenoSeleccionado = null);
                        }
                      },
                    ),
                    children: [
                      if (_usarMapaLocal)
                        _mapaLocal!.capa()
                      else if (!_cargandoMapaLocal || _sateliteActivo)
                        _MapaBaseEnLinea(
                          satelite: _sateliteActivo,
                          reset: _reinicioTiles.stream,
                          onTileError: _registrarErrorDeTile,
                          tileProviderFactory: widget.tileProviderFactory,
                        ),
                      PolygonLayer(
                        polygons: [
                          ...terrenosVisibles
                              .where((terreno) => terreno.tieneLimite)
                              .expand(_poligonosDelTerreno),
                          if (_bordeBorrador.length >= 3)
                            Polygon(
                              points: List.of(_bordeBorrador),
                              color: _colorBorrador.withValues(alpha: 0.18),
                              borderStrokeWidth: 0,
                            ),
                        ],
                      ),
                      if (_bordeBorrador.length >= 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: List.of(_bordeBorrador),
                              color: _colorBorrador,
                              strokeWidth: 3.5,
                              borderColor: Colors.white,
                              borderStrokeWidth: 2,
                            ),
                            if (_bordeBorrador.length >= 3)
                              Polyline(
                                points: [
                                  _bordeBorrador.last,
                                  _bordeBorrador.first,
                                ],
                                color: _colorBorrador,
                                strokeWidth: 3,
                                borderColor: Colors.white,
                                borderStrokeWidth: 1,
                                pattern: StrokePattern.dashed(segments: [8, 6]),
                              ),
                          ],
                        ),
                      MarkerLayer(
                        markers: terrenosVisibles
                            .map(_markerForTerreno)
                            .toList(),
                      ),
                      if (_ubicacionActual != null)
                        MarkerLayer(
                          markers: [
                            _markerForCurrentLocation(_ubicacionActual!),
                          ],
                        ),
                      if (_bordeBorrador.isNotEmpty)
                        MarkerLayer(
                          markers: [
                            for (
                              var index = 0;
                              index < _bordeBorrador.length;
                              index++
                            )
                              _markerForDraftPoint(
                                point: _bordeBorrador[index],
                                number: index + 1,
                                color: _colorBorrador,
                              ),
                          ],
                        ),
                      Positioned(
                        left: 14,
                        right: 14,
                        bottom: 48,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: MediaQuery.sizeOf(context).height * 0.46,
                          ),
                          child: SingleChildScrollView(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: _buildMapBottomPanel(
                                context,
                                terrains: terrenosVisibles,
                                selectedTerrain: terrenoSeleccionado,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_usarMapaLocal)
                        SimpleAttributionWidget(
                          alignment: Alignment.bottomLeft,
                          source: const Text(
                            'OpenStreetMap contributors · Protomaps',
                            style: TextStyle(fontSize: 10),
                          ),
                          onTap: _abrirAtribucionOpenStreetMap,
                        )
                      else if (!_cargandoMapaLocal || _sateliteActivo)
                        _atribucionMapaEnLinea(_sateliteActivo),
                    ],
                  ),
                ),
              ),
              if (_mostrarErrorMapa)
                Positioned(
                  top: 98,
                  left: 14,
                  right: 76,
                  child: _buildMapErrorBanner(context),
                ),
              if (_dibujandoBorde || _puedeAdministrar)
                Positioned(
                  top: 14,
                  left: 14,
                  right: 78,
                  child: _dibujandoBorde
                      ? _buildMapHeader(context, terrenosVisibles.length)
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: _buildMapScopeFilter(context),
                        ),
                ),
              Positioned(top: 14, right: 14, child: _buildToolRail(context)),
            ],
          );
        },
      ),
    );
  }
}
