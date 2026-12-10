import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Verifica al interlocutor antes de habilitar los mensajes sobre Nearby.
class ConfianzaChatCercano {
  ConfianzaChatCercano({
    required String cuentaPublicId,
    required String contactoPublicId,
    required this.etiqueta,
    required bool busca,
    required this.enviar,
  }) : _llave = 'chat_cercano_v2:$cuentaPublicId:$contactoPublicId',
       _lado = busca ? 0 : 1;

  static const protocolo = 'agrovida-chat-cercano-v2';
  static const _longitudClave = 32;
  static const _maximoDatos = 16384;
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );
  static final _aleatorio = Random.secure();
  static final _aes = AesGcm.with256bits();
  static final _hmac = Hmac.sha256();
  static final _hkdf = Hkdf(hmac: _hmac, outputLength: _longitudClave);

  final String etiqueta;
  final Future<void> Function(Uint8List) enviar;
  final String _llave;
  final int _lado;
  final _reto = _aleatorioSeguro();
  List<int>? _retoRemoto;
  List<int>? _aporte;
  List<int>? _aporteRemoto;
  SecretKey? _claveGuardada;
  SecretKey? _claveSesion;
  bool _recibioPrueba = false;

  bool get autenticada => _claveSesion != null;
  bool get pideCodigo => _recibioPrueba && !autenticada && _aporte == null;

  Future<void> iniciar() async {
    final guardada = _leerBytes(
      await _storage.read(key: _llave),
      _longitudClave,
    );
    if (guardada != null) _claveGuardada = SecretKey(guardada);
    await _enviar({'tipo': 'reto', 'datos': base64Encode(_reto)});
  }

  Future<void> confirmar() async {
    if (!pideCodigo) return;
    final aporte = _aleatorioSeguro();
    _aporte = aporte;
    await _enviar({'tipo': 'aporte', 'datos': base64Encode(aporte)});
    await _guardarSiAmbosConfirmaron();
  }

  Future<Map<String, Object?>?> recibir(Uint8List datos) async {
    if (datos.length > _maximoDatos) return null;
    final paquete = _leerMapa(datos);
    final contenido = paquete?['datos'];
    switch (paquete?['tipo']) {
      case 'reto' when _retoRemoto == null:
        final reto = _leerBytes(contenido, _longitudClave);
        if (reto == null) throw const FormatException('Reto inválido');
        _retoRemoto = reto;
        final guardada = _claveGuardada;
        final prueba = guardada == null ? null : await _prueba(guardada, _lado);
        await _enviar({
          'tipo': 'prueba',
          'datos': prueba == null ? null : base64Encode(prueba.bytes),
        });
      case 'prueba' when _retoRemoto != null && !_recibioPrueba:
        _recibioPrueba = true;
        final prueba = _leerBytes(contenido, _longitudClave);
        final guardada = _claveGuardada;
        if (prueba != null &&
            guardada != null &&
            await _prueba(guardada, 1 - _lado) == Mac(prueba)) {
          await _activar(guardada);
        }
      case 'aporte'
          when _recibioPrueba && !autenticada && _aporteRemoto == null:
        final aporte = _leerBytes(contenido, _longitudClave);
        if (aporte == null) {
          throw const FormatException('Confirmación inválida');
        }
        _aporteRemoto = aporte;
        await _guardarSiAmbosConfirmaron();
      case 'cifrado' when _claveSesion != null:
        final bytes = _leerBytes(contenido);
        if (bytes == null ||
            bytes.length < _aes.nonceLength + _aes.macAlgorithm.macLength) {
          throw const FormatException('Mensaje cifrado inválido');
        }
        final caja = SecretBox.fromConcatenation(
          bytes,
          nonceLength: _aes.nonceLength,
          macLength: _aes.macAlgorithm.macLength,
        );
        final plano = await _aes.decrypt(
          caja,
          secretKey: _claveSesion!,
          aad: [1 - _lado],
        );
        return _leerMapa(plano);
    }
    return null;
  }

  Future<void> enviarSeguro(Map<String, Object?> paquete) async {
    final caja = await _aes.encrypt(
      utf8.encode(jsonEncode(paquete)),
      secretKey: _claveSesion!,
      aad: [_lado],
    );
    await _enviar({
      'tipo': 'cifrado',
      'datos': base64Encode(caja.concatenation()),
    });
  }

  Future<void> _guardarSiAmbosConfirmaron() async {
    final aporte = _aporte;
    final remoto = _aporteRemoto;
    if (aporte == null || remoto == null) return;
    // Los aportes se intercambian sobre el enlace confirmado con el código.
    final clave = await _derivar(SecretKey(_ordenar(aporte, remoto)), 'pareja');
    await _storage.write(
      key: _llave,
      value: base64Encode(await clave.extractBytes()),
    );
    await _activar(clave);
  }

  Future<void> _activar(SecretKey clave) async {
    _claveSesion = await _derivar(clave, 'mensajes');
  }

  List<int> get _transcripcion => [
    ...utf8.encode(etiqueta),
    ..._ordenar(_reto, _retoRemoto!),
  ];

  Future<Mac> _prueba(SecretKey clave, int lado) =>
      _hmac.calculateMac([..._transcripcion, lado], secretKey: clave);

  Future<SecretKey> _derivar(SecretKey clave, String uso) => _hkdf.deriveKey(
    secretKey: clave,
    nonce: _transcripcion,
    info: utf8.encode(uso),
  );

  List<int> _ordenar(List<int> local, List<int> remota) =>
      _lado == 0 ? [...local, ...remota] : [...remota, ...local];

  Future<void> _enviar(Map<String, Object?> paquete) =>
      enviar(utf8.encode(jsonEncode(paquete)));

  static List<int> _aleatorioSeguro() => List.generate(
    _longitudClave,
    (_) => _aleatorio.nextInt(256),
    growable: false,
  );

  static Uint8List? _leerBytes(Object? valor, [int? longitud]) {
    if (valor is! String) return null;
    try {
      final bytes = base64Decode(valor);
      return longitud == null || bytes.length == longitud ? bytes : null;
    } on FormatException {
      return null;
    }
  }

  static Map<String, Object?>? _leerMapa(List<int> bytes) {
    try {
      final Object? mapa = jsonDecode(utf8.decode(bytes));
      return mapa is Map<String, Object?> ? mapa : null;
    } on FormatException {
      return null;
    }
  }
}
