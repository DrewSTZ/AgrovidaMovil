import 'auth_repository.dart';

typedef ObtenerSesionMovil = AuthenticatedUser? Function();

({bool vigente, String? autorizacion}) credencialParaTrabajador(
  ObtenerSesionMovil? obtenerSesion,
  String trabajadorPublicId,
) {
  final sesion = obtenerSesion?.call();
  final vigente =
      obtenerSesion == null ||
      sesion?.tieneParcelaAsignada(trabajadorPublicId) == true;
  final token = sesion?.accessToken.trim() ?? '';
  return (
    vigente: vigente,
    autorizacion: vigente && token.isNotEmpty ? 'Bearer $token' : null,
  );
}
