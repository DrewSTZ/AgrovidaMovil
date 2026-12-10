import 'trabajador_asignable.dart';

class ActividadCatalogo {
  const ActividadCatalogo({required this.parcelas, required this.empleados});

  final List<ParcelaActividad> parcelas;
  final List<TrabajadorAsignable> empleados;
}

class ParcelaActividad {
  const ParcelaActividad({
    required this.publicId,
    required this.nombre,
    this.responsablesPublicIds,
    this.ciclos,
  });

  final String publicId;
  final String nombre;
  final Set<String>? responsablesPublicIds;
  final List<CicloActividad>? ciclos;

  bool admite(TrabajadorAsignable empleado) =>
      responsablesPublicIds?.contains(empleado.publicId.toLowerCase()) ?? true;
}

class CicloActividad {
  const CicloActividad({
    required this.publicId,
    required this.nombre,
    this.estado = '',
  });

  final String publicId;
  final String nombre;
  final String estado;
}
