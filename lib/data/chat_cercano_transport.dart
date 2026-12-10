import 'package:flutter/services.dart';

enum ModoChatCercano { buscar, recibir }

abstract interface class ChatCercanoTransport {
  Stream<Map<Object?, Object?>> get eventos;

  Future<void> iniciar(String sesion, String etiqueta, ModoChatCercano modo);
  Future<void> verificar(String sesion, bool aceptar);
  Future<void> enviar(String sesion, Uint8List datos);
  Future<void> detener(String sesion);
}

abstract interface class ChatGrupoCercanoTransport {
  Stream<Map<Object?, Object?>> get eventos;
  Future<void> iniciarGrupo(
    String sesion,
    String etiqueta,
    List<String> integrantes,
  );
  Future<void> verificarEnlace(String sesion, String endpoint, bool aceptar);
  Future<void> enviarEnlace(String sesion, String endpoint, Uint8List datos);
  Future<void> cerrarEnlace(String sesion, String endpoint);
  Future<void> detener(String sesion);
}

class NearbyChatTransport
    implements ChatCercanoTransport, ChatGrupoCercanoTransport {
  const NearbyChatTransport();

  static const _metodos = MethodChannel('agrovida/chat_cercano');
  static const _eventos = EventChannel('agrovida/chat_cercano/eventos');
  static final _flujo = _eventos
      .receiveBroadcastStream()
      .where((evento) => evento is Map)
      .cast<Map<Object?, Object?>>();

  @override
  Stream<Map<Object?, Object?>> get eventos => _flujo;

  @override
  Future<void> iniciar(String sesion, String etiqueta, ModoChatCercano modo) =>
      _metodos.invokeMethod('iniciar', {
        'sesion': sesion,
        'etiqueta': etiqueta,
        'recibir': modo == ModoChatCercano.recibir,
      });

  @override
  Future<void> verificar(String sesion, bool aceptar) => _metodos.invokeMethod(
    'verificar',
    {'sesion': sesion, 'aceptar': aceptar},
  );

  @override
  Future<void> enviar(String sesion, Uint8List datos) =>
      _metodos.invokeMethod('enviar', {'sesion': sesion, 'datos': datos});

  @override
  Future<void> detener(String sesion) =>
      _metodos.invokeMethod('detener', {'sesion': sesion});

  @override
  Future<void> iniciarGrupo(
    String sesion,
    String etiqueta,
    List<String> integrantes,
  ) => _metodos.invokeMethod('iniciar', {
    'sesion': sesion,
    'etiqueta': etiqueta,
    'integrantes': integrantes,
  });

  @override
  Future<void> verificarEnlace(String sesion, String endpoint, bool aceptar) =>
      _metodos.invokeMethod('verificar', {
        'sesion': sesion,
        'endpoint': endpoint,
        'aceptar': aceptar,
      });

  @override
  Future<void> enviarEnlace(String sesion, String endpoint, Uint8List datos) =>
      _metodos.invokeMethod('enviar', {
        'sesion': sesion,
        'endpoint': endpoint,
        'datos': datos,
      });

  @override
  Future<void> cerrarEnlace(String sesion, String endpoint) => _metodos
      .invokeMethod('cerrarEnlace', {'sesion': sesion, 'endpoint': endpoint});
}
