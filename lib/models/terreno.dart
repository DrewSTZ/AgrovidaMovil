import 'dart:convert';
import 'dart:math' as math;

import 'asignado_parcela.dart';

class PuntoBorde {
  const PuntoBorde({required this.latitud, required this.longitud});

  final double latitud;
  final double longitud;

  Map<String, double> toMap() => {'latitud': latitud, 'longitud': longitud};

  factory PuntoBorde.fromMap(Map<String, Object?> map) {
    return PuntoBorde(
      latitud: (map['latitud'] as num).toDouble(),
      longitud: (map['longitud'] as num).toDouble(),
    );
  }
}

class Terreno {
  const Terreno({
    this.id,
    this.parcelaPublicId = '',
    this.trabajadorPublicId = '',
    this.trabajadoresAsignados,
    this.creador,
    this.creadoPorUsuarioPublicId,
    this.tieneCicloActivo,
    this.accesoAdministrativo = false,
    required this.nombre,
    required this.propietario,
    this.fincaNombre = '',
    this.fincaDescripcion = '',
    this.descripcion = '',
    required this.latitud,
    required this.longitud,
    required this.creadoEn,
    this.limite = const [],
  });

  final int? id;
  final String parcelaPublicId;
  final String trabajadorPublicId;
  final List<AsignadoParcela>? trabajadoresAsignados;
  final AsignadoParcela? creador;
  final String? creadoPorUsuarioPublicId;

  /// Null indica que todavía no se pudo verificar el ciclo de la parcela.
  final bool? tieneCicloActivo;

  // La copia local anterior a la verificación por rol tiene alcance desconocido.
  final bool? accesoAdministrativo;
  final String nombre;
  final String propietario;
  final String fincaNombre;
  final String fincaDescripcion;
  final String descripcion;
  final double latitud;
  final double longitud;
  final DateTime creadoEn;
  final List<PuntoBorde> limite;

  bool get tieneLimite => limite.length >= 3;

  double? get areaHectareas {
    if (!tieneLimite) return null;
    const metrosPorRadian = 6371000.0;
    final origen = limite.first;
    final escalaY = math.pi / 180 * metrosPorRadian;
    final escalaX = escalaY * math.cos(origen.latitud * math.pi / 180);
    var areaDoble = 0.0;
    for (var i = 0; i < limite.length; i++) {
      final actual = limite[i];
      final siguiente = limite[(i + 1) % limite.length];
      areaDoble +=
          (actual.longitud - origen.longitud) *
              (siguiente.latitud - origen.latitud) -
          (siguiente.longitud - origen.longitud) *
              (actual.latitud - origen.latitud);
    }
    return areaDoble.abs() * escalaX * escalaY / 20000;
  }

  bool visiblePara(String workerPublicId, {required bool esAdministrador}) {
    final workerId = workerPublicId.trim().toLowerCase();
    if (workerId.isEmpty ||
        trabajadorPublicId.trim().toLowerCase() != workerId) {
      return false;
    }
    if (esAdministrador) return true;
    return trabajadoresAsignados?.any(
          (persona) => persona.publicId.trim().toLowerCase() == workerId,
        ) ??
        accesoAdministrativo == false;
  }

  Terreno copyWith({
    int? id,
    String? parcelaPublicId,
    String? trabajadorPublicId,
    bool? accesoAdministrativo,
    String? nombre,
    String? propietario,
    String? fincaNombre,
    String? fincaDescripcion,
    String? descripcion,
    double? latitud,
    double? longitud,
    DateTime? creadoEn,
    List<PuntoBorde>? limite,
  }) {
    return Terreno(
      id: id ?? this.id,
      parcelaPublicId: parcelaPublicId ?? this.parcelaPublicId,
      trabajadorPublicId: trabajadorPublicId ?? this.trabajadorPublicId,
      trabajadoresAsignados: trabajadoresAsignados,
      creador: creador,
      creadoPorUsuarioPublicId: creadoPorUsuarioPublicId,
      tieneCicloActivo: tieneCicloActivo,
      accesoAdministrativo: accesoAdministrativo ?? this.accesoAdministrativo,
      nombre: nombre ?? this.nombre,
      propietario: propietario ?? this.propietario,
      fincaNombre: fincaNombre ?? this.fincaNombre,
      fincaDescripcion: fincaDescripcion ?? this.fincaDescripcion,
      descripcion: descripcion ?? this.descripcion,
      latitud: latitud ?? this.latitud,
      longitud: longitud ?? this.longitud,
      creadoEn: creadoEn ?? this.creadoEn,
      limite: limite ?? this.limite,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'parcela_public_id': parcelaPublicId,
      'trabajador_public_id': trabajadorPublicId,
      'trabajadores_asignados_json': trabajadoresAsignados == null
          ? null
          : jsonEncode(trabajadoresAsignados),
      'creador_parcela_json':
          creador == null && creadoPorUsuarioPublicId == null
          ? null
          : jsonEncode({
              ...?creador?.toJson(),
              if (creadoPorUsuarioPublicId != null)
                'userPublicId': creadoPorUsuarioPublicId,
            }),
      'acceso_administrativo': switch (accesoAdministrativo) {
        true => 1,
        false => 0,
        null => null,
      },
      'tiene_ciclo_activo': switch (tieneCicloActivo) {
        true => 1,
        false => 0,
        null => null,
      },
      'nombre': nombre,
      'propietario': propietario,
      'finca_nombre': fincaNombre,
      'finca_descripcion': fincaDescripcion,
      'descripcion': descripcion,
      'latitud': latitud,
      'longitud': longitud,
      'creado_en': creadoEn.toIso8601String(),
      'limite_json': jsonEncode(limite.map((punto) => punto.toMap()).toList()),
    };
  }

  factory Terreno.fromMap(Map<String, Object?> map) {
    final creadorGuardado = _mapaCreador(map['creador_parcela_json']);
    final usuarioCreador = creadorGuardado?['userPublicId'];
    return Terreno(
      id: map['id'] as int?,
      parcelaPublicId: map['parcela_public_id'] as String? ?? '',
      trabajadorPublicId: map['trabajador_public_id'] as String? ?? '',
      trabajadoresAsignados: _asignadosDesdeJson(
        map['trabajadores_asignados_json'],
      ),
      creador: creadorGuardado == null
          ? null
          : AsignadoParcela.fromJson(creadorGuardado),
      creadoPorUsuarioPublicId: usuarioCreador is String
          ? usuarioCreador
          : null,
      accesoAdministrativo: switch (map['acceso_administrativo']) {
        1 => true,
        0 => false,
        _ => null,
      },
      tieneCicloActivo: switch (map['tiene_ciclo_activo']) {
        1 => true,
        0 => false,
        _ => null,
      },
      nombre: map['nombre'] as String,
      propietario: map['propietario'] as String,
      fincaNombre: map['finca_nombre'] as String? ?? '',
      fincaDescripcion: map['finca_descripcion'] as String? ?? '',
      descripcion: map['descripcion'] as String? ?? '',
      latitud: (map['latitud'] as num).toDouble(),
      longitud: (map['longitud'] as num).toDouble(),
      creadoEn: DateTime.parse(map['creado_en'] as String),
      limite: _limiteDesdeJson(map['limite_json']),
    );
  }

  static Map<Object?, Object?>? _mapaCreador(Object? datos) {
    if (datos is! String) return null;
    try {
      final valor = jsonDecode(datos);
      return valor is Map ? valor : null;
    } on FormatException {
      return null;
    }
  }

  static List<AsignadoParcela>? _asignadosDesdeJson(Object? datos) {
    if (datos is! String) return null;
    try {
      final lista = jsonDecode(datos);
      if (lista is! List) return null;
      return List.unmodifiable(
        lista
            .whereType<Map>()
            .map(AsignadoParcela.fromJson)
            .whereType<AsignadoParcela>(),
      );
    } on FormatException {
      return null;
    }
  }

  static List<PuntoBorde> _limiteDesdeJson(Object? rawJson) {
    if (rawJson is! String || rawJson.trim().isEmpty) return const [];

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return const [];

      return decoded
          .whereType<Map>()
          .map((punto) => PuntoBorde.fromMap(Map<String, Object?>.from(punto)))
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }
}
