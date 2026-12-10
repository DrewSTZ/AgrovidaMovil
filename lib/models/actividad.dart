enum EstadoActividad {
  pendiente,
  asignada,
  enProceso,
  completada,
  cancelada,
  desconocido,
}

enum PrioridadActividad { baja, media, alta, critica }

extension PrioridadActividadLabel on PrioridadActividad {
  String get value => name.toUpperCase();

  String get label => switch (this) {
    PrioridadActividad.baja => 'Baja',
    PrioridadActividad.media => 'Media',
    PrioridadActividad.alta => 'Alta',
    PrioridadActividad.critica => 'Crítica',
  };

  static PrioridadActividad fromValue(Object? value) {
    return switch (value?.toString().trim().toUpperCase()) {
      'BAJA' => PrioridadActividad.baja,
      'ALTA' => PrioridadActividad.alta,
      'CRITICA' => PrioridadActividad.critica,
      _ => PrioridadActividad.media,
    };
  }
}

const tiposActividad = {
  'RIEGO': 'Riego',
  'INSPECCION': 'Inspección',
  'FERTILIZACION': 'Fertilización',
  'TRATAMIENTO': 'Tratamiento',
  'MONITOREO': 'Monitoreo',
  'COSECHA': 'Cosecha',
  'MANTENIMIENTO': 'Mantenimiento',
};

String nombreTipoActividad(String tipo) {
  final codigo = tipo.trim().toUpperCase();
  return tiposActividad[codigo] ??
      switch (codigo) {
        'CONTROL_PLAGAS' => 'Control de plagas',
        'OTRO' => 'Otro',
        _ => tipo,
      };
}

extension EstadoActividadLabel on EstadoActividad {
  String get value => switch (this) {
    EstadoActividad.pendiente => 'PENDIENTE',
    EstadoActividad.asignada => 'ASIGNADA',
    EstadoActividad.enProceso => 'EN_PROCESO',
    EstadoActividad.completada => 'COMPLETADA',
    EstadoActividad.cancelada => 'CANCELADA',
    EstadoActividad.desconocido => 'DESCONOCIDO',
  };

  String get label => switch (this) {
    EstadoActividad.pendiente => 'Pendiente',
    EstadoActividad.asignada => 'Asignada',
    EstadoActividad.enProceso => 'En proceso',
    EstadoActividad.completada => 'Completada',
    EstadoActividad.cancelada => 'Cancelada',
    EstadoActividad.desconocido => 'Sin estado',
  };

  static EstadoActividad fromValue(Object? value) =>
      switch (value?.toString().trim().toUpperCase()) {
        'PENDIENTE' => EstadoActividad.pendiente,
        'ASIGNADA' => EstadoActividad.asignada,
        'EN_PROCESO' => EstadoActividad.enProceso,
        'COMPLETADA' || 'REALIZADA' => EstadoActividad.completada,
        'CANCELADA' => EstadoActividad.cancelada,
        _ => EstadoActividad.desconocido,
      };
}

class Actividad {
  const Actividad({
    this.id,
    this.actividadPublicId = '',
    this.terrenoId,
    this.parcelaPublicId = '',
    this.responsablePublicId = '',
    this.cicloPublicId = '',
    required this.tipo,
    this.titulo = '',
    required this.descripcion,
    this.prioridad = PrioridadActividad.media,
    required this.estado,
    required this.fecha,
    this.evidenciaRuta,
    required this.creadoEn,
  });

  final int? id;
  final String actividadPublicId;
  final int? terrenoId;
  final String parcelaPublicId;
  final String responsablePublicId;
  final String cicloPublicId;
  final String tipo;
  final String titulo;
  final String descripcion;
  final PrioridadActividad prioridad;
  final EstadoActividad estado;
  final DateTime fecha;
  final String? evidenciaRuta;
  final DateTime creadoEn;

  Actividad copyWith({
    int? id,
    String? actividadPublicId,
    int? terrenoId,
    String? parcelaPublicId,
    String? responsablePublicId,
    String? tipo,
    String? titulo,
    String? descripcion,
    PrioridadActividad? prioridad,
    EstadoActividad? estado,
    DateTime? fecha,
    String? evidenciaRuta,
    DateTime? creadoEn,
  }) {
    return Actividad(
      id: id ?? this.id,
      actividadPublicId: actividadPublicId ?? this.actividadPublicId,
      terrenoId: terrenoId ?? this.terrenoId,
      parcelaPublicId: parcelaPublicId ?? this.parcelaPublicId,
      responsablePublicId: responsablePublicId ?? this.responsablePublicId,
      cicloPublicId: cicloPublicId,
      tipo: tipo ?? this.tipo,
      titulo: titulo ?? this.titulo,
      descripcion: descripcion ?? this.descripcion,
      prioridad: prioridad ?? this.prioridad,
      estado: estado ?? this.estado,
      fecha: fecha ?? this.fecha,
      evidenciaRuta: evidenciaRuta ?? this.evidenciaRuta,
      creadoEn: creadoEn ?? this.creadoEn,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'actividad_public_id': actividadPublicId,
      'terreno_id': terrenoId,
      'parcela_public_id': parcelaPublicId,
      'responsable_public_id': responsablePublicId,
      'tipo': tipo,
      'titulo': titulo,
      'descripcion': descripcion,
      'prioridad': prioridad.value,
      'estado': estado.value,
      'fecha': fecha.toIso8601String(),
      'evidencia_ruta': evidenciaRuta,
      'creado_en': creadoEn.toIso8601String(),
    };
  }

  factory Actividad.fromMap(Map<String, Object?> map) {
    return Actividad(
      id: map['id'] as int?,
      actividadPublicId: map['actividad_public_id'] as String? ?? '',
      terrenoId: map['terreno_id'] as int,
      parcelaPublicId: map['parcela_public_id'] as String? ?? '',
      responsablePublicId: map['responsable_public_id'] as String? ?? '',
      tipo: map['tipo'] as String,
      titulo: map['titulo'] as String? ?? '',
      descripcion: map['descripcion'] as String,
      prioridad: PrioridadActividadLabel.fromValue(map['prioridad']),
      estado: EstadoActividadLabel.fromValue(map['estado']),
      fecha: DateTime.parse(map['fecha'] as String),
      evidenciaRuta: map['evidencia_ruta'] as String?,
      creadoEn: DateTime.parse(map['creado_en'] as String),
    );
  }

  String get tipoLabel => nombreTipoActividad(tipo);
}
