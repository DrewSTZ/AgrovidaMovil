import '../models/terreno.dart';

class TerrenoCreationResult {
  const TerrenoCreationResult({
    required this.isSuccess,
    required this.message,
    this.reintentable = false,
    this.confirmacionPendiente = false,
  });

  final bool isSuccess;
  final String message;
  final bool reintentable;
  final bool confirmacionPendiente;
}

typedef TerrenoCreator =
    Future<TerrenoCreationResult> Function(
      Terreno terreno, {
      required List<String> trabajadoresPublicIds,
    });

class TerrenoUpdateResult {
  const TerrenoUpdateResult({required this.isSuccess, required this.message});

  final bool isSuccess;
  final String message;
}

typedef TerrenoUpdater = Future<TerrenoUpdateResult> Function(Terreno terreno);

typedef AgregarPersonalTerreno =
    Future<TerrenoUpdateResult> Function(
      Terreno terreno,
      List<String> trabajadoresPublicIds,
    );

typedef PublicarEdicionTerreno =
    Future<TerrenoUpdateResult> Function(
      Terreno original,
      Terreno editado, {
      required Future<bool> Function(Terreno actual, List<String> campos)
      confirmarConflictos,
    });

({Terreno terreno, List<String> conflictos}) prepararEdicionTerreno(
  Terreno original,
  Terreno borrador,
  Terreno actual,
) {
  final cambioNombre = borrador.nombre != original.nombre;
  final cambioDescripcion = borrador.descripcion != original.descripcion;
  return (
    terreno: actual.copyWith(
      nombre: cambioNombre ? borrador.nombre : actual.nombre,
      descripcion: cambioDescripcion
          ? borrador.descripcion
          : actual.descripcion,
    ),
    conflictos: [
      if (cambioNombre &&
          actual.nombre != original.nombre &&
          actual.nombre != borrador.nombre)
        'Nombre',
      if (cambioDescripcion &&
          actual.descripcion != original.descripcion &&
          actual.descripcion != borrador.descripcion)
        'Descripción',
    ],
  );
}

class TerrenoDeletionResult {
  const TerrenoDeletionResult({required this.isSuccess, required this.message});

  final bool isSuccess;
  final String message;
}

typedef TerrenoDeleter =
    Future<TerrenoDeletionResult> Function(Terreno terreno);
