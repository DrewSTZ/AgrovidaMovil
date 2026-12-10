class AsignadoParcela {
  const AsignadoParcela({
    required this.publicId,
    this.nombre = '',
    this.rol = '',
  });

  final String publicId;
  final String nombre;
  final String rol;

  static AsignadoParcela? fromJson(Map<Object?, Object?> datos) {
    String texto(Object? valor) => valor is String ? valor.trim() : '';

    final id = texto(
      datos['publicId'] ??
          datos['trabajadorPublicId'] ??
          datos['trabajador_public_id'] ??
          datos['public_id'],
    ).toLowerCase();
    if (id.isEmpty) return null;
    final nombre = texto(datos['fullName'] ?? datos['nombre']);
    final partes = [
      texto(datos['names'] ?? datos['nombres']),
      texto(datos['lastNames'] ?? datos['apellidos']),
    ];
    final rol = switch (texto(datos['role'] ?? datos['rol']).toLowerCase()) {
      'trabajador' => 'Trabajador',
      'supervisor' => 'Supervisor',
      'administrador' => 'Administrador',
      _ => '',
    };
    return AsignadoParcela(
      publicId: id,
      nombre: nombre.isEmpty
          ? partes.where((parte) => parte.isNotEmpty).join(' ')
          : nombre,
      rol: rol,
    );
  }

  Map<String, String> toJson() => {
    'publicId': publicId,
    'nombre': nombre,
    'rol': rol,
  };
}
