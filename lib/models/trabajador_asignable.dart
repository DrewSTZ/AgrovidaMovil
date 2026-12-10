class TrabajadorAsignable {
  const TrabajadorAsignable({
    required this.publicId,
    required this.nombre,
    required this.correo,
    required this.rol,
    this.usuario = '',
  });

  final String publicId;
  final String nombre;
  final String correo;
  final String rol;
  final String usuario;

  String get identificadorVisible => correo.isNotEmpty ? correo : usuario;

  String get nombreVisible => nombre.isNotEmpty ? nombre : identificadorVisible;
}

typedef CargarTrabajadoresAsignables =
    Future<List<TrabajadorAsignable>> Function();

class CatalogoAsignablesException implements Exception {
  const CatalogoAsignablesException(this.mensaje);

  final String mensaje;
}
