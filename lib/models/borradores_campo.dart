import 'actividad.dart';
import 'terreno.dart';
import 'trabajador_asignable.dart';

enum EstadoEnvioBorrador {
  pendiente,
  enviando,
  rechazado,
  porConfirmar;

  bool get permiteEditar => this == rechazado;

  String get etiqueta => switch (this) {
    pendiente => 'Envío pendiente',
    enviando => 'Enviando…',
    rechazado => 'Revisar borrador',
    porConfirmar => 'Envío por confirmar',
  };
}

class EnvioBorrador {
  const EnvioBorrador(this.estado, [this.mensaje]);

  static const interrumpido = EnvioBorrador(
    EstadoEnvioBorrador.porConfirmar,
    'Verifica si el registro aparece en el servidor antes de volver a enviarlo.',
  );

  final EstadoEnvioBorrador estado;
  final String? mensaje;

  Map<String, Object?> toJson() => {'estado': estado.name, 'mensaje': mensaje};

  factory EnvioBorrador.fromJson(Map datos) {
    final estado = EstadoEnvioBorrador.values.byName(datos['estado'] as String);
    return estado == EstadoEnvioBorrador.enviando
        ? interrumpido
        : EnvioBorrador(estado, datos['mensaje'] as String?);
  }
}

class BorradorTerreno {
  const BorradorTerreno({
    required this.id,
    required this.terreno,
    required this.asignados,
    this.original,
  });

  final String id;
  final Terreno terreno;
  final List<TrabajadorAsignable> asignados;
  final Terreno? original;

  bool get esEdicion => original != null;
  bool get completo =>
      !esEdicion &&
      terreno.parcelaPublicId.isEmpty &&
      terreno.nombre.trim().isNotEmpty &&
      terreno.propietario.trim().isNotEmpty &&
      terreno.fincaNombre.trim().isNotEmpty &&
      (terreno.areaHectareas ?? 0) > 0;

  Map<String, Object?> toJson() => {
    'id': id,
    'terreno': terreno.toMap(),
    if (original case final parcela?) 'original': parcela.toMap(),
    'asignados': [
      for (final cuenta in asignados)
        {
          'id': cuenta.publicId,
          'nombre': cuenta.nombre,
          'correo': cuenta.correo,
          'usuario': cuenta.usuario,
          'rol': cuenta.rol,
        },
    ],
  };

  factory BorradorTerreno.fromJson(Map<String, Object?> datos) =>
      BorradorTerreno(
        id: datos['id'] as String,
        terreno: Terreno.fromMap(
          Map<String, Object?>.from(datos['terreno'] as Map),
        ),
        original: switch (datos['original']) {
          final Map parcela => Terreno.fromMap(
            Map<String, Object?>.from(parcela),
          ),
          null => null,
          _ => throw const FormatException(
            'Versión original de la parcela inválida.',
          ),
        },
        asignados: List.unmodifiable([
          for (final cuenta in datos['asignados'] as List)
            TrabajadorAsignable(
              publicId: cuenta['id'] as String,
              nombre: cuenta['nombre'] as String,
              correo: cuenta['correo'] as String,
              usuario: cuenta['usuario'] as String,
              rol: cuenta['rol'] as String,
            ),
        ]),
      );
}

class DatosBorradorActividad {
  const DatosBorradorActividad({
    this.parcelaId,
    this.responsableId,
    this.cicloId,
    this.tipo,
    this.fecha,
    this.prioridad = PrioridadActividad.media,
    this.titulo = '',
    this.descripcion = '',
  });

  final String? parcelaId;
  final String? responsableId;
  final String? cicloId;
  final String? tipo;
  final DateTime? fecha;
  final PrioridadActividad prioridad;
  final String titulo;
  final String descripcion;

  bool get completo =>
      (parcelaId?.trim().isNotEmpty ?? false) &&
      (responsableId?.trim().isNotEmpty ?? false) &&
      tiposActividad.containsKey(tipo) &&
      fecha != null &&
      titulo.trim().isNotEmpty &&
      titulo.trim().runes.length <= 150;

  Actividad paraRegistrar({String? cicloConfirmado}) => Actividad(
    parcelaPublicId: parcelaId!,
    responsablePublicId: responsableId!,
    cicloPublicId: cicloConfirmado ?? cicloId ?? '',
    tipo: tipo!,
    titulo: titulo,
    descripcion: descripcion,
    prioridad: prioridad,
    estado: EstadoActividad.asignada,
    fecha: fecha!,
    creadoEn: DateTime.now(),
  );

  Map<String, Object?> toJson() => {
    'parcelaId': parcelaId,
    'responsableId': responsableId,
    'cicloId': cicloId,
    'tipo': tipo,
    'fecha': fecha?.toIso8601String(),
    'prioridad': prioridad.value,
    'titulo': titulo,
    'descripcion': descripcion,
  };

  factory DatosBorradorActividad.fromJson(Map<String, Object?> datos) =>
      DatosBorradorActividad(
        parcelaId: datos['parcelaId'] as String?,
        responsableId: datos['responsableId'] as String?,
        cicloId: datos['cicloId'] as String?,
        tipo: datos['tipo'] as String?,
        fecha: DateTime.tryParse(datos['fecha'] as String? ?? ''),
        prioridad: PrioridadActividadLabel.fromValue(datos['prioridad']),
        titulo: datos['titulo'] as String,
        descripcion: datos['descripcion'] as String,
      );
}

class BorradorActividad {
  const BorradorActividad({required this.id, required this.datos});

  final String id;
  final DatosBorradorActividad datos;

  Map<String, Object?> toJson() => {'id': id, ...datos.toJson()};

  factory BorradorActividad.fromJson(Map<String, Object?> datos) =>
      BorradorActividad(
        id: datos['id'] as String,
        datos: DatosBorradorActividad.fromJson(datos),
      );
}
