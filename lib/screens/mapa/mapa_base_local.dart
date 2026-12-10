import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import 'package:latlong2/latlong.dart';
import 'package:pmtiles/pmtiles.dart';

part 'mapa_estilo_local.dart';

class MapaBaseLocal extends vt.VectorTileProvider {
  MapaBaseLocal._(this._archivo)
    : _limites = LatLngBounds(
        _archivo.header.minPosition,
        _archivo.header.maxPosition,
      );

  static const _asset = 'assets/mapas/guatemala.pmtiles';
  static final _tema = const vt.ThemeReader().read(_estiloGuatemala);

  final PmTilesArchive _archivo;
  final LatLngBounds _limites;
  final _cargas = vt.SingleFlight<vt.TileKey, vt.TileResponse>();
  late final _proveedores = vt.TileProviders({'guatemala': this});
  bool _cerrado = false;

  static Future<MapaBaseLocal> cargar() async {
    final datos = await rootBundle.load(_asset);
    final archivo = await PmTilesArchive.fromBytes(
      datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes),
    );
    return MapaBaseLocal._(archivo);
  }

  bool cubre(LatLng punto) => _limites.contains(punto);

  Widget capa() => vt.VectorTileLayer(
    theme: _tema,
    tileProviders: _proveedores,
    tileOffset: vt.TileOffset.none,
    diskCacheMaximumSizeInBytes: 0,
  );

  @override
  String get cacheKey => '$_asset@2026-12-08';

  @override
  int get minimumZoom => _archivo.header.minZoom;

  @override
  int get maximumZoom => _archivo.header.maxZoom;

  @override
  bool get cacheBytesToDisk => false;

  @override
  Future<vt.TileResponse> load(
    vt.TileKey tile, {
    vt.CancellationToken? cancellation,
  }) {
    return _cargas.run(tile, (token) async {
      if (_cerrado || token.isCancelled) {
        return const vt.TileResponseCancelled();
      }
      if (!tile.isValid || tile.z < minimumZoom || tile.z > maximumZoom) {
        return const vt.TileResponseNotFound();
      }

      try {
        final tesela = await _archivo.tile(
          ZXY(tile.z, tile.x, tile.y).toTileId(),
        );
        if (_cerrado || token.isCancelled) {
          return const vt.TileResponseCancelled();
        }
        // El renderizador nativo descomprime en un isolate para no frenar el mapa.
        final bytes = kIsWeb ? tesela.bytes() : tesela.compressedBytes();
        return vt.TileResponseData(
          bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
        );
      } on TileNotFoundException {
        return const vt.TileResponseNotFound();
      } catch (error) {
        return vt.TileResponseError(error);
      }
    }, cancellation: cancellation);
  }

  @override
  void dispose() {
    _cerrado = true;
    _cargas.clear();
    unawaited(_archivo.close());
    super.dispose();
  }
}
