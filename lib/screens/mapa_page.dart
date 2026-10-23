import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/actividad_repository.dart';
import '../data/auth_repository.dart';
import '../models/terreno.dart';
import '../state/terreno_creation.dart';
import '../state/terreno_store.dart';
import '../widgets/lote_editor_panel.dart';
import '../widgets/mapa_referencias_satelitales.dart';
import '../widgets/terreno_form_dialog.dart';
import 'terreno_detalle_page.dart';

part 'mapa/mapa_selection.dart';
part 'mapa/mapa_panels.dart';
part 'mapa/mapa_controls.dart';
part 'mapa/mapa_actions.dart';

enum _MapScope { mias, todas }

class MapaPage extends StatefulWidget {
  const MapaPage({
    super.key,
    required this.terrenoStore,
    this.terrenoInicial,
    this.tileProviderFactory,
    this.onCreateTerreno,
    this.onUpdateTerreno,
    this.authenticatedUser,
    this.actividadApiRepository,
    this.onOpenTerrains,
    this.iniciarDelimitacion = false,
  });

  final TerrenoStore terrenoStore;
  final Terreno? terrenoInicial;
  // Cada capa necesita su propio proveedor para cerrar sus conexiones al salir.
  // La fábrica también permite comprobar el mapa sin peticiones de red.
  final TileProvider Function()? tileProviderFactory;
  final TerrenoCreator? onCreateTerreno;
  final TerrenoUpdater? onUpdateTerreno;
  final AuthenticatedUser? authenticatedUser;
  final ActividadApiRepository? actividadApiRepository;
  final VoidCallback? onOpenTerrains;
  final bool iniciarDelimitacion;

  @override
  State<MapaPage> createState() => _MapaPageState();
}

class _MapaPageState extends State<MapaPage> {
  static const _guatemala = LatLng(14.6349, -90.5069);
  static const _urlMapaEstandar =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const _urlMapaSatelital =
      'https://services.arcgisonline.com/ArcGIS/rest/services/'
      'World_Imagery/MapServer/tile/{z}/{y}/{x}';
  static const _zoomMaximo = 19.0;
  static const _zoomNativoMapaEstandar = 19;

  // En varias zonas rurales Esri deja de tener imágenes antes del nivel 19.
  // Reutilizar el nivel 18 evita solicitar los mosaicos grises de error.
  static const _zoomNativoMapaSatelital = 18;

  static const _colorTerreno = Color(0xFF14452F);
  static const _colorTerrenoSeleccionado = Color(0xFF1E7B4B);
  static const _colorBorrador = Color(0xFF1E7B4B);

  final _mapController = MapController();
  final _reinicioTiles = StreamController<void>.broadcast();
  final List<LatLng> _bordeBorrador = [];
  late final TileProvider _tileProvider;
  Timer? _temporizadorErrorMapa;
  LatLng? _ubicacionActual;
  double? _precisionUbicacionMetros;
  Terreno? _terrenoSeleccionado;
  bool _dibujandoBorde = false;
  _MapScope _mapScope = _MapScope.mias;
  bool _sateliteActivo = false;
  bool _mostrarErrorMapa = false;
  bool _actualizacionErrorPendiente = false;
  int _erroresDeTiles = 0;

  @override
  void initState() {
    super.initState();
    _terrenoSeleccionado = widget.terrenoInicial;
    _dibujandoBorde = widget.iniciarDelimitacion;
    if (widget.terrenoInicial != null &&
        !_esTerrenoPropio(widget.terrenoInicial!)) {
      _mapScope = _MapScope.todas;
    }
    _tileProvider =
        widget.tileProviderFactory?.call() ??
        NetworkTileProvider(
          cachingProvider: BuiltInMapCachingProvider.getOrCreateInstance(
            maxCacheSize: 300 * 1024 * 1024,
          ),
        );
  }

  @override
  void dispose() {
    _temporizadorErrorMapa?.cancel();
    _reinicioTiles.close();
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
          final terrenosVisibles = _mapScope == _MapScope.mias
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
                      initialCenter: widget.terrenoInicial == null
                          ? _guatemala
                          : LatLng(
                              widget.terrenoInicial!.latitud,
                              widget.terrenoInicial!.longitud,
                            ),
                      initialZoom: widget.terrenoInicial == null ? 7 : 16,
                      initialCameraFit: _ajusteInicialDelTerreno(),
                      minZoom: 5,
                      maxZoom: _sateliteActivo
                          ? _zoomNativoMapaSatelital.toDouble()
                          : _zoomMaximo,
                      onTap: (_, point) {
                        if (_dibujandoBorde) {
                          _agregarPuntoAlBorde(point);
                        } else if (_terrenoSeleccionado != null) {
                          setState(() => _terrenoSeleccionado = null);
                        }
                      },
                    ),
                    children: [
                      TileLayer(
                        key: const ValueKey('mapa-base'),
                        urlTemplate: _sateliteActivo
                            ? _urlMapaSatelital
                            : _urlMapaEstandar,
                        userAgentPackageName: 'com.agrovida.agrovida_movil',
                        tileProvider: _tileProvider,
                        maxNativeZoom: _sateliteActivo
                            ? _zoomNativoMapaSatelital
                            : _zoomNativoMapaEstandar,
                        maxZoom: _sateliteActivo
                            ? _zoomNativoMapaSatelital.toDouble()
                            : _zoomMaximo,
                        panBuffer: 1,
                        keepBuffer: 3,
                        tileDisplay: const TileDisplay.fadeIn(
                          duration: Duration(milliseconds: 140),
                          reloadStartOpacity: 0.35,
                        ),
                        evictErrorTileStrategy:
                            EvictErrorTileStrategy.notVisibleRespectMargin,
                        reset: _reinicioTiles.stream,
                        errorTileCallback: _registrarErrorDeTile,
                      ),
                      if (_sateliteActivo)
                        MapaReferenciasSatelitales(
                          maxNativeZoom: _zoomNativoMapaSatelital,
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
                      RichAttributionWidget(
                        alignment: AttributionAlignment.bottomLeft,
                        attributions: [
                          TextSourceAttribution(
                            _sateliteActivo
                                ? 'Imagery © Esri'
                                : 'OpenStreetMap contributors',
                            onTap: () => launchUrl(
                              Uri.parse(
                                _sateliteActivo
                                    ? 'https://www.esri.com/en-us/legal/terms/full-master-agreement'
                                    : 'https://www.openstreetmap.org/copyright',
                              ),
                            ),
                          ),
                          if (_sateliteActivo)
                            TextSourceAttribution(
                              'Límites y vías: Esri, HERE, Garmin, '
                              '© OpenStreetMap contributors y comunidad GIS',
                              onTap: () => launchUrl(
                                Uri.parse(
                                  'https://www.arcgis.com/home/item.html'
                                  '?id=716b600dbbac433faa4bec9220c76b3a',
                                ),
                              ),
                            ),
                        ],
                      ),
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
