part of '../mapa_page.dart';

void _abrirAtribucionOpenStreetMap() {
  launchUrl(Uri.parse('https://www.openstreetmap.org/copyright'));
}

Widget _atribucionMapaEnLinea(bool satelite) => RichAttributionWidget(
  alignment: AttributionAlignment.bottomLeft,
  attributions: [
    if (!satelite)
      TextSourceAttribution(
        'OpenStreetMap contributors',
        onTap: _abrirAtribucionOpenStreetMap,
      )
    else ...[
      TextSourceAttribution(
        'Imagery © Esri',
        onTap: () => launchUrl(
          Uri.parse(
            'https://www.esri.com/en-us/legal/terms/full-master-agreement',
          ),
        ),
      ),
      TextSourceAttribution(
        'Límites y vías: Esri, HERE, Garmin, '
        '© OpenStreetMap contributors y comunidad GIS',
        onTap: () => launchUrl(
          Uri.parse(
            'https://www.arcgis.com/home/item.html?id=716b600dbbac433faa4bec9220c76b3a',
          ),
        ),
      ),
    ],
  ],
);

class _MapaBaseEnLinea extends StatefulWidget {
  const _MapaBaseEnLinea({
    required this.satelite,
    required this.reset,
    required this.onTileError,
    required this.tileProviderFactory,
  });

  final bool satelite;
  final Stream<void> reset;
  final ErrorTileCallBack onTileError;
  final TileProvider Function()? tileProviderFactory;

  @override
  State<_MapaBaseEnLinea> createState() => _MapaBaseEnLineaState();
}

class _MapaBaseEnLineaState extends State<_MapaBaseEnLinea> {
  static const _urlEstandar = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const _urlSatelital =
      'https://services.arcgisonline.com/ArcGIS/rest/services/'
      'World_Imagery/MapServer/tile/{z}/{y}/{x}';

  // TileLayer libera este proveedor cuando se vuelve al mapa local.
  late final _proveedor =
      widget.tileProviderFactory?.call() ??
      NetworkTileProvider(
        cachingProvider: BuiltInMapCachingProvider.getOrCreateInstance(
          maxCacheSize: 300 * 1024 * 1024,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final zoomNativo = widget.satelite
        ? _MapaPageState._zoomNativoMapaSatelital
        : _MapaPageState._zoomMaximo.toInt();
    return Stack(
      fit: StackFit.expand,
      children: [
        TileLayer(
          key: const ValueKey('mapa-base'),
          urlTemplate: widget.satelite ? _urlSatelital : _urlEstandar,
          userAgentPackageName: 'com.agrovida.agrovida_movil',
          tileProvider: _proveedor,
          maxNativeZoom: zoomNativo,
          maxZoom: zoomNativo.toDouble(),
          panBuffer: 1,
          keepBuffer: 3,
          tileDisplay: const TileDisplay.fadeIn(
            duration: Duration(milliseconds: 140),
            reloadStartOpacity: 0.35,
          ),
          evictErrorTileStrategy:
              EvictErrorTileStrategy.notVisibleRespectMargin,
          reset: widget.reset,
          errorTileCallback: widget.onTileError,
        ),
        if (widget.satelite)
          MapaReferenciasSatelitales(
            maxNativeZoom: zoomNativo,
            reset: widget.reset,
            onTileError: widget.onTileError,
            tileProviderFactory: widget.tileProviderFactory,
          ),
      ],
    );
  }
}
