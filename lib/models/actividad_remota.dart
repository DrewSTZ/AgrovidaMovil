import 'actividad.dart';

enum ActividadAccion {
  iniciar('Iniciar', EstadoActividad.enProceso),
  completar('Completar', EstadoActividad.completada),
  cancelar('Cancelar actividad', EstadoActividad.cancelada);

  const ActividadAccion(this.label, this.estadoDestino);

  final String label;
  final EstadoActividad estadoDestino;
}

class ActividadRemota {
  const ActividadRemota({
    required this.publicId,
    required this.parcelaPublicId,
    required this.parcelaNombre,
    required this.responsablePublicId,
    required this.responsableNombre,
    required this.cicloNombre,
    required this.titulo,
    required this.descripcion,
    required this.tipo,
    required this.estado,
    required this.prioridad,
    required this.fechaProgramada,
    required this.fechaInicio,
    required this.fechaFinalizacion,
  });

  final String publicId;
  final String parcelaPublicId;
  final String parcelaNombre;
  final String responsablePublicId;
  final String responsableNombre;
  final String cicloNombre;
  final String titulo;
  final String descripcion;
  final String tipo;
  final EstadoActividad estado;
  final PrioridadActividad prioridad;
  final DateTime? fechaProgramada;
  final DateTime? fechaInicio;
  final DateTime? fechaFinalizacion;

  bool asignadaA(String workerPublicId) =>
      workerPublicId.trim().isNotEmpty &&
      responsablePublicId.toLowerCase() == workerPublicId.trim().toLowerCase();

  ActividadRemota conEstado(EstadoActividad estado) => ActividadRemota(
    publicId: publicId,
    parcelaPublicId: parcelaPublicId,
    parcelaNombre: parcelaNombre,
    responsablePublicId: responsablePublicId,
    responsableNombre: responsableNombre,
    cicloNombre: cicloNombre,
    titulo: titulo,
    descripcion: descripcion,
    tipo: tipo,
    estado: estado,
    prioridad: prioridad,
    fechaProgramada: fechaProgramada,
    fechaInicio: fechaInicio,
    fechaFinalizacion: fechaFinalizacion,
  );

  Map<String, Object?> toJson() => {
    'publicId': publicId,
    'parcelaPublicId': parcelaPublicId,
    'parcelaNombre': parcelaNombre,
    'responsablePublicId': responsablePublicId,
    'responsableNombre': responsableNombre,
    'cicloNombre': cicloNombre,
    'titulo': titulo,
    'descripcion': descripcion,
    'tipo': tipo,
    'estado': estado.value,
    'prioridad': prioridad.value,
    'fechaProgramada': fechaProgramada?.toIso8601String(),
    'fechaInicio': fechaInicio?.toIso8601String(),
    'fechaFinalizacion': fechaFinalizacion?.toIso8601String(),
  };

  ActividadAccion? accionDisponible({
    required bool puedeAdministrar,
    required bool puedeEjecutar,
    required String workerPublicId,
  }) {
    if (puedeAdministrar) {
      return estado == EstadoActividad.enProceso
          ? ActividadAccion.cancelar
          : null;
    }
    if (!puedeEjecutar || !asignadaA(workerPublicId)) return null;
    return switch (estado) {
      EstadoActividad.asignada => ActividadAccion.iniciar,
      EstadoActividad.enProceso => ActividadAccion.completar,
      _ => null,
    };
  }

  factory ActividadRemota.fromJson(Map<String, Object?> json) {
    String campo(
      List<String> claves, [
      Object? objeto,
      List<String>? anidadas,
    ]) {
      final directo = _texto(json, claves);
      return directo.isNotEmpty || objeto is! Map
          ? directo
          : _texto(objeto, anidadas ?? claves);
    }

    final publicId = campo([
      'publicId',
      'public_id',
      'actividadPublicId',
      'actividad_public_id',
    ]);
    final titulo = campo(['titulo']);
    if (publicId.isEmpty || titulo.isEmpty) {
      throw const FormatException(
        'Falta el identificador o título de la actividad.',
      );
    }
    final parcela = json['parcela'];
    final responsable = json['responsable'];
    return ActividadRemota(
      publicId: publicId,
      parcelaPublicId: campo(
        ['parcelaPublicId', 'parcela_public_id'],
        parcela,
        ['publicId', 'public_id'],
      ),
      parcelaNombre: campo(
        ['parcelaNombre', 'parcela_nombre', 'nombre_parcela'],
        parcela,
        ['nombre'],
      ),
      responsablePublicId: campo(
        ['responsablePublicId', 'responsable_public_id'],
        responsable,
        ['publicId', 'public_id', 'trabajadorPublicId', 'trabajador_public_id'],
      ),
      responsableNombre: campo(
        ['responsableNombre', 'responsable_nombre', 'nombre_responsable'],
        responsable,
        ['fullName', 'nombreCompleto', 'nombre', 'username'],
      ),
      cicloNombre: campo(
        ['cicloNombre', 'ciclo_nombre'],
        json['ciclo'],
        ['nombre'],
      ),
      titulo: titulo,
      descripcion: campo(['descripcion']),
      tipo: campo(['tipo']),
      estado: EstadoActividadLabel.fromValue(json['estado']),
      prioridad: PrioridadActividadLabel.fromValue(json['prioridad']),
      fechaProgramada: DateTime.tryParse(
        campo(['fechaProgramada', 'fecha_programada']),
      ),
      fechaInicio: DateTime.tryParse(campo(['fechaInicio', 'fecha_inicio'])),
      fechaFinalizacion: DateTime.tryParse(
        campo(['fechaFinalizacion', 'fecha_finalizacion']),
      ),
    );
  }

  static String _texto(Map<Object?, Object?> json, List<String> claves) {
    for (final clave in claves) {
      final valor = json[clave];
      if (valor is String && valor.trim().isNotEmpty) return valor.trim();
    }
    return '';
  }
}
