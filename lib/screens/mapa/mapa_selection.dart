// ignore_for_file: invalid_use_of_protected_member

part of '../mapa_page.dart';

extension _MapaSelection on _MapaPageState {
  Color _colorDelTerreno(Terreno terreno) {
    return _esTerrenoSeleccionado(terreno)
        ? _MapaPageState._colorTerrenoSeleccionado
        : _MapaPageState._colorTerreno;
  }

  Terreno? _terrenoVigente(List<Terreno> terrenos) {
    final selected = _terrenoSeleccionado;
    if (selected == null) return null;
    for (final terreno in terrenos) {
      if (_esMismoTerreno(terreno, selected)) return terreno;
    }
    return null;
  }

  bool _esTerrenoSeleccionado(Terreno terreno) {
    final selected = _terrenoSeleccionado;
    return selected != null && _esMismoTerreno(terreno, selected);
  }

  bool _esMismoTerreno(Terreno a, Terreno b) {
    if (a.id != null && b.id != null) return a.id == b.id;
    if (a.parcelaPublicId.isNotEmpty && b.parcelaPublicId.isNotEmpty) {
      return a.parcelaPublicId == b.parcelaPublicId;
    }
    return a.creadoEn == b.creadoEn;
  }

  CameraFit? _ajusteInicialDelTerreno() {
    final terreno = widget.terrenoInicial;
    if (terreno == null || !terreno.tieneLimite) return null;

    final puntos = terreno.limite
        .map((punto) => LatLng(punto.latitud, punto.longitud))
        .toList(growable: false);
    return CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(puntos),
      padding: const EdgeInsets.fromLTRB(48, 180, 48, 150),
      minZoom: 5,
      maxZoom: 18,
    );
  }

  Iterable<Polygon> _poligonosDelTerreno(Terreno terreno) {
    final puntos = terreno.limite
        .map((punto) => LatLng(punto.latitud, punto.longitud))
        .toList(growable: false);
    final color = _colorDelTerreno(terreno);
    final selected = _esTerrenoSeleccionado(terreno);
    return [
      // Un halo claro mantiene el borde visible sobre vegetación y calles.
      Polygon(
        points: puntos,
        borderColor: Colors.white,
        borderStrokeWidth: selected ? 7 : 5,
      ),
      Polygon(
        points: puntos,
        color: color.withValues(
          alpha: selected ? 0.28 : (_sateliteActivo ? 0.20 : 0.12),
        ),
        borderColor: color,
        borderStrokeWidth: selected ? 4 : 2.5,
      ),
    ];
  }

  Marker _markerForTerreno(Terreno terreno) {
    final selected = _esTerrenoSeleccionado(terreno);
    return Marker(
      point: LatLng(terreno.latitud, terreno.longitud),
      width: selected ? 132 : 48,
      height: selected ? 72 : 48,
      child: Semantics(
        label: 'Terreno ${terreno.nombre}',
        button: true,
        child: GestureDetector(
          onTap: _dibujandoBorde
              ? null
              : () {
                  setState(() => _terrenoSeleccionado = terreno);
                  _enfocarTerreno(terreno);
                },
          child: Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: selected ? 50 : 44,
                height: selected ? 50 : 44,
                decoration: BoxDecoration(
                  color: _colorDelTerreno(terreno),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.eco_outlined,
                  color: selected ? _MapaPageState._colorTerreno : Colors.white,
                  size: 25,
                ),
              ),
              if (selected)
                Positioned(
                  bottom: 0,
                  child: Material(
                    color: Colors.white,
                    elevation: 3,
                    shadowColor: Colors.black26,
                    borderRadius: BorderRadius.circular(9),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 112),
                        child: Text(
                          terreno.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _MapaPageState._colorTerreno,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
