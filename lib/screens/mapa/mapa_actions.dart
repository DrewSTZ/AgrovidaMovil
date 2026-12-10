// ignore_for_file: invalid_use_of_protected_member

part of '../mapa_page.dart';

extension _MapaActions on _MapaPageState {
  Future<void> _irAMiUbicacion() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!mounted) return;
      _mostrarUbicacionNoDisponible(
        'Activa la ubicación del teléfono para centrar el mapa.',
        abrirAjustesUbicacion: true,
      );
      return;
    }

    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }

    if (!mounted) return;
    if (permiso == LocationPermission.denied) {
      _mostrarUbicacionNoDisponible('No se concedió el permiso de ubicación.');
      return;
    }
    if (permiso == LocationPermission.deniedForever) {
      _mostrarUbicacionNoDisponible(
        'El permiso está bloqueado. Actívalo desde los ajustes de la aplicación.',
        abrirAjustesAplicacion: true,
      );
      return;
    }

    try {
      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      final ubicacion = LatLng(posicion.latitude, posicion.longitude);
      setState(() {
        _ubicacionActual = ubicacion;
        _precisionUbicacionMetros = posicion.accuracy;
        _terrenoSeleccionado = null;
      });
      _mapController.move(ubicacion, 17);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Ubicación encontrada (precisión aprox. ${posicion.accuracy.round()} m).',
          ),
        ),
      );
    } on LocationServiceDisabledException {
      if (!mounted) return;
      _mostrarUbicacionNoDisponible(
        'No fue posible obtener la ubicación. Activa el GPS e inténtalo de nuevo.',
        abrirAjustesUbicacion: true,
      );
    } catch (_) {
      if (!mounted) return;
      _mostrarUbicacionNoDisponible(
        'No se pudo obtener la ubicación. Revisa el GPS y vuelve a intentarlo.',
      );
    }
  }

  Future<void> _openRouteToTerrain(Terreno terrain) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination='
      '${terrain.latitud},${terrain.longitud}',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir la ruta.')),
      );
    }
  }

  void _mostrarUbicacionNoDisponible(
    String mensaje, {
    bool abrirAjustesUbicacion = false,
    bool abrirAjustesAplicacion = false,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        action: abrirAjustesUbicacion || abrirAjustesAplicacion
            ? SnackBarAction(
                label: 'Ajustes',
                onPressed: () {
                  if (abrirAjustesAplicacion) {
                    Geolocator.openAppSettings();
                  } else {
                    Geolocator.openLocationSettings();
                  }
                },
              )
            : null,
      ),
    );
  }

  void _enfocarTerreno(Terreno terreno) {
    _mapController.move(LatLng(terreno.latitud, terreno.longitud), 16);
  }

  void _iniciarDibujoDeBorde() {
    if (!_puedeAdministrar) return;
    setState(() {
      _dibujandoBorde = true;
      _terrenoSeleccionado = null;
      _bordeBorrador.clear();
    });
  }

  void _agregarPuntoAlBorde(LatLng point) {
    setState(() => _bordeBorrador.add(point));
  }

  void _deshacerUltimoPunto() {
    if (_bordeBorrador.isEmpty) return;
    setState(_bordeBorrador.removeLast);
  }

  void _cancelarDibujoDeBorde() {
    setState(() {
      _dibujandoBorde = false;
      _bordeBorrador.clear();
    });
  }

  Future<void> _guardarBordeComoTerreno() async {
    if (_guardandoBorde || !_puedeAdministrar || _bordeBorrador.length < 3) {
      return;
    }
    _guardandoBorde = true;

    try {
      final borde = List<LatLng>.from(_bordeBorrador);
      final limite = borde
          .map(
            (punto) =>
                PuntoBorde(latitud: punto.latitude, longitud: punto.longitude),
          )
          .toList(growable: false);
      final centro = _centroDelBorde(borde);
      final formulario = await showTerrenoFormDialog(
        context,
        latitud: centro.latitude,
        longitud: centro.longitude,
        limite: limite,
        cargarAsignables: widget.cargarAsignables,
        guardarBorrador: widget.guardarBorrador,
        propietariosExistentes: widget.terrenoStore.terrenos
            .map((terreno) => terreno.propietario)
            .toList(growable: false),
      );

      if (formulario == null ||
          !mounted ||
          !_puedeAdministrar ||
          !_dibujandoBorde) {
        return;
      }

      final result = formulario.esBorrador
          ? const TerrenoCreationResult(
              isSuccess: true,
              message: 'Borrador guardado. Puedes retomarlo desde Terrenos.',
            )
          : await _crearTerreno(formulario);
      if (!mounted) return;
      if (!result.isSuccess) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result.message)));
        return;
      }
      setState(() {
        _dibujandoBorde = false;
        _bordeBorrador.clear();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar el lote.')),
      );
    } finally {
      _guardandoBorde = false;
    }
  }

  Future<TerrenoCreationResult> _crearTerreno(
    TerrenoFormResult formulario,
  ) async {
    final terreno = formulario.terreno;
    final creator = widget.onCreateTerreno;
    if (creator != null) {
      return creator(
        terreno,
        trabajadoresPublicIds: formulario.trabajadoresPublicIds,
      );
    }
    if (formulario.trabajadoresPublicIds.isNotEmpty) {
      return const TerrenoCreationResult(
        isSuccess: false,
        message:
            'Se necesita conexión con el servidor para asignar la parcela.',
      );
    }

    await widget.terrenoStore.crear(terreno);
    return TerrenoCreationResult(
      isSuccess: true,
      message:
          'Lote "${terreno.nombre}" guardado con ${terreno.limite.length} puntos.',
    );
  }

  LatLng _centroDelBorde(List<LatLng> puntos) {
    final latitud =
        puntos.fold<double>(0, (suma, punto) => suma + punto.latitude) /
        puntos.length;
    final longitud =
        puntos.fold<double>(0, (suma, punto) => suma + punto.longitude) /
        puntos.length;
    return LatLng(latitud, longitud);
  }

  double _hectareasAproximadas(List<LatLng> puntos) {
    if (puntos.length < 3) return 0;

    const radioTierraMetros = 6371000.0;
    final latitudReferencia =
        puntos.map((punto) => punto.latitude).reduce((a, b) => a + b) /
        puntos.length;
    final cosenoReferencia = math.cos(latitudReferencia * math.pi / 180);
    double suma = 0;

    for (var indice = 0; indice < puntos.length; indice++) {
      final actual = puntos[indice];
      final siguiente = puntos[(indice + 1) % puntos.length];
      final xActual =
          actual.longitude *
          math.pi /
          180 *
          radioTierraMetros *
          cosenoReferencia;
      final yActual = actual.latitude * math.pi / 180 * radioTierraMetros;
      final xSiguiente =
          siguiente.longitude *
          math.pi /
          180 *
          radioTierraMetros *
          cosenoReferencia;
      final ySiguiente = siguiente.latitude * math.pi / 180 * radioTierraMetros;
      suma += xActual * ySiguiente - xSiguiente * yActual;
    }

    return suma.abs() / 2 / 10000;
  }

  double _perimetroAproximado(List<LatLng> puntos) {
    if (puntos.length < 2) return 0;
    const distancia = Distance();
    var metros = 0.0;
    for (var i = 1; i < puntos.length; i++) {
      metros += distancia(puntos[i - 1], puntos[i]);
    }
    if (puntos.length >= 3) metros += distancia(puntos.last, puntos.first);
    return metros;
  }
}
