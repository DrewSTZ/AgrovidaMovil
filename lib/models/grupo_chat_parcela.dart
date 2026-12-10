import 'asignado_parcela.dart';
import 'chat_local.dart';
import 'terreno.dart';

class GrupoChatParcela {
  const GrupoChatParcela._(
    this.publicId,
    this.nombre,
    this.miembros,
    this.creadorId,
    this.cuenta,
    this.tieneCicloActivo,
  );

  final String publicId;
  final String nombre;
  final List<ContactoChat> miembros;
  final String? creadorId;
  final ContactoChat cuenta;
  final bool? tieneCicloActivo;

  String? get impedimentoObservacion => switch (tieneCicloActivo) {
    true => null,
    false =>
      'La parcela necesita un ciclo de cultivo activo para registrar observaciones.',
    null =>
      'Actualiza los grupos con internet para verificar el ciclo de cultivo.',
  };

  List<ContactoChat> get destinatarios => miembros
      .where((miembro) => miembro.publicId != cuenta.publicId)
      .toList(growable: false);

  static GrupoChatParcela? paraTrabajador(
    Terreno terreno,
    ContactoChat trabajador, {
    ContactoChat? cuentaLogin,
  }) {
    final parcelaId = ContactoChat.normalizarId(terreno.parcelaPublicId);
    if (parcelaId == null ||
        ContactoChat.normalizarId(terreno.trabajadorPublicId) !=
            trabajador.publicId) {
      return null;
    }

    final creador = terreno.creador;
    final trabajadorCreador = ContactoChat.normalizarId(creador?.publicId);
    final usuarioCreador = ContactoChat.normalizarId(
      terreno.creadoPorUsuarioPublicId,
    );
    final creadorId = trabajadorCreador ?? usuarioCreador;
    final cuenta =
        trabajadorCreador == null &&
            usuarioCreador != null &&
            cuentaLogin?.publicId == usuarioCreador
        ? cuentaLogin!
        : trabajador;
    final asignados =
        terreno.trabajadoresAsignados ?? const <AsignadoParcela>[];
    final equipo = <String, ContactoChat>{};
    for (final persona in asignados) {
      final id = ContactoChat.normalizarId(persona.publicId);
      if (id == null) continue;
      final contacto = id == trabajador.publicId
          ? cuenta
          : ContactoChat.desdeDatos(id, persona.nombre);
      if (contacto != null) equipo[contacto.publicId] = contacto;
    }
    if (creadorId != null) {
      equipo[creadorId] = creadorId == cuenta.publicId
          ? cuenta
          : ContactoChat.desdeDatos(creadorId, creador?.nombre) ??
                equipo[creadorId] ??
                ContactoChat(publicId: creadorId, nombre: 'Administrador');
    }
    if (!equipo.containsKey(cuenta.publicId)) return null;
    return GrupoChatParcela._(
      parcelaId,
      terreno.nombre.trim().isEmpty ? 'Parcela' : terreno.nombre,
      List.unmodifiable(equipo.values),
      creadorId,
      cuenta,
      terreno.tieneCicloActivo,
    );
  }
}
