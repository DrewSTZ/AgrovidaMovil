// ignore_for_file: invalid_use_of_protected_member

part of '../mapa_page.dart';

extension _MapaControls on _MapaPageState {
  bool _esTerrenoPropio(Terreno terrain) =>
      widget.authenticatedUser?.tieneParcelaAsignada(
        terrain.trabajadorPublicId,
      ) ??
      false;

  void _openTerrainDetails(Terreno terrain) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => ListenableBuilder(
          listenable: widget.terrenoStore,
          builder: (context, _) {
            final actual =
                widget.terrenoStore.terrenos
                    .where((terreno) => terreno.id == terrain.id)
                    .firstOrNull ??
                terrain;
            return TerrenoDetallePage(
              terreno: actual,
              authenticatedUser: widget.authenticatedUser,
              cargarAsignables: widget.cargarAsignables,
              onAgregarPersonal: widget.onAgregarPersonal,
              onRefreshTerreno: widget.terrenoStore.refrescar,
              onOpenActivities: widget.onOpenActivities == null
                  ? null
                  : () => widget.onOpenActivities?.call(actual),
            );
          },
        ),
      ),
    );
  }

  void _mostrarVistaGeneral() {
    setState(() => _terrenoSeleccionado = null);
    _mapController.move(_MapaPageState._guatemala, 7);
  }

  void _alternarCapa() {
    final activarSatelite = !_sateliteActivo;
    final camara = _mapController.camera;
    if (activarSatelite &&
        camara.zoom > _MapaPageState._zoomNativoMapaSatelital) {
      _mapController.move(
        camara.center,
        _MapaPageState._zoomNativoMapaSatelital.toDouble(),
      );
    }
    _temporizadorErrorMapa?.cancel();
    setState(() {
      _sateliteActivo = activarSatelite;
      _erroresDeTiles = 0;
      _mostrarErrorMapa = false;
    });
  }

  Widget _buildMapErrorBanner(BuildContext context) {
    return Material(
      elevation: 3,
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          children: [
            Icon(
              Icons.cloud_off_outlined,
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'No se pudo cargar parte del mapa. Revisa tu conexión.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: _reintentarMapa,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  void _registrarErrorDeTile(TileImage _, Object _, StackTrace? _) {
    if (_usarMapaLocal) return;
    _erroresDeTiles++;
    if (_erroresDeTiles < 3 ||
        _mostrarErrorMapa ||
        _actualizacionErrorPendiente) {
      return;
    }

    _actualizacionErrorPendiente = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _actualizacionErrorPendiente = false;
      if (!mounted ||
          _mostrarErrorMapa ||
          _usarMapaLocal ||
          _erroresDeTiles < 3) {
        return;
      }

      if (_sateliteActivo && _hayCoberturaLocal) {
        _alternarCapa();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Satélite no disponible. Se abrió el mapa local.'),
          ),
        );
        return;
      }

      setState(() => _mostrarErrorMapa = true);
      _temporizadorErrorMapa?.cancel();
      _temporizadorErrorMapa = Timer(const Duration(seconds: 10), () {
        if (mounted) setState(() => _mostrarErrorMapa = false);
      });
    });
  }

  void _reintentarMapa() {
    _temporizadorErrorMapa?.cancel();
    setState(() {
      _erroresDeTiles = 0;
      _mostrarErrorMapa = false;
    });
    _reinicioTiles.add(null);
  }

  Marker _markerForCurrentLocation(LatLng ubicacion) {
    return Marker(
      point: ubicacion,
      width: 36,
      height: 36,
      child: Semantics(
        label: _precisionUbicacionMetros == null
            ? 'Mi ubicación actual'
            : 'Mi ubicación actual, precisión aproximada de ${_precisionUbicacionMetros!.round()} metros',
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.person_pin_circle, color: Colors.white),
        ),
      ),
    );
  }

  Marker _markerForDraftPoint({
    required LatLng point,
    required int number,
    required Color color,
  }) {
    return Marker(
      point: point,
      width: 32,
      height: 32,
      child: IgnorePointer(
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Colors.black38,
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            '$number',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
