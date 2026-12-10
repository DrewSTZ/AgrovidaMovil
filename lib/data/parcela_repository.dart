import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/network/api_response_parser.dart';
import '../config/api_config.dart';
import '../models/actividad_catalogo.dart';
import '../models/asignado_parcela.dart';
import '../models/chat_local.dart';
import '../models/terreno.dart';
import '../models/trabajador_asignable.dart';
import 'auth_repository.dart';
import 'contactos_chat_local.dart';
import 'sesion_api_movil.dart';

class ParcelaResult {
  const ParcelaResult({
    required this.isSuccess,
    this.message,
    this.data = const {},
    this.parcelaPublicId = '',
    this.reintentable = false,
    this.confirmacionPendiente = false,
  });

  final bool isSuccess;
  final String? message;
  final Map<String, Object?> data;
  final String parcelaPublicId;
  final bool reintentable;
  final bool confirmacionPendiente;
}

class ParcelasListadoResult {
  const ParcelasListadoResult({
    required this.isSuccess,
    this.parcelas = const [],
    this.message,
  });

  final bool isSuccess;
  final List<Terreno> parcelas;
  final String? message;
}

abstract interface class ParcelaSyncRepository {
  Future<ParcelasListadoResult> listar({required String workerPublicId});
}

abstract interface class ContactosChatSyncRepository {
  Future<String?> actualizarContactos(AuthenticatedUser usuario);
}

abstract interface class ParcelaAsignacionRepository {
  Future<List<TrabajadorAsignable>> listarAsignables({
    required String workerPublicId,
  });

  Future<ParcelaResult> agregarPersonal({
    required String workerPublicId,
    required String parcelaPublicId,
    required List<String> trabajadoresPublicIds,
  });
}

abstract interface class ParcelaActividadRepository {
  Future<ActividadCatalogo> listarOpcionesActividad({
    required String workerPublicId,
  });
}

abstract interface class ParcelaRepository {
  Future<ParcelaResult> crear({
    required String workerPublicId,
    required Terreno terreno,
    List<String> trabajadoresPublicIds = const [],
  });

  Future<ParcelaResult> editar({
    required String workerPublicId,
    required String parcelaPublicId,
    required Terreno terreno,
  });

  Future<ParcelaResult> eliminar({
    required String workerPublicId,
    required String parcelaPublicId,
  });

  void dispose();
}

class _SesionParcelasNoVigente implements Exception {
  const _SesionParcelasNoVigente();

  @override
  String toString() => 'Vuelve a iniciar sesión para consultar el listado.';
}

class HttpParcelaRepository
    implements
        ParcelaRepository,
        ParcelaSyncRepository,
        ContactosChatSyncRepository,
        ParcelaAsignacionRepository,
        ParcelaActividadRepository {
  HttpParcelaRepository({
    http.Client? client,
    Uri? trabajadoresAsignablesUrl,
    ContactosChatLocal? contactosChatLocal,
    this._sesionActual,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _trabajadoresAsignablesUrl =
           trabajadoresAsignablesUrl ?? ApiConfig.trabajadoresAsignablesUrl,
       _contactosChatLocal = contactosChatLocal ?? ContactosChatLocal.instance,
       _ownsClient = client == null;

  final http.Client _client;
  final Uri _trabajadoresAsignablesUrl;
  final ContactosChatLocal _contactosChatLocal;
  final ObtenerSesionMovil? _sesionActual;
  final bool _ownsClient;
  final Duration timeout;

  @override
  Future<List<TrabajadorAsignable>> listarAsignables({
    required String workerPublicId,
  }) async {
    try {
      final data = await _consultarCatalogo(
        _trabajadoresAsignablesUrl,
        workerPublicId,
      );
      return _empleadosFrom(data);
    } on _SesionParcelasNoVigente {
      throw const CatalogoAsignablesException(
        'Vuelve a iniciar sesión para cargar el personal disponible.',
      );
    } on TimeoutException {
      throw const CatalogoAsignablesException(
        'El servidor tardó demasiado en cargar el personal.',
      );
    } on SocketException {
      throw const CatalogoAsignablesException(
        'No hay conexión con el servidor de parcelas.',
      );
    } on http.ClientException {
      throw const CatalogoAsignablesException(
        'No se pudo conectar con el servidor de parcelas.',
      );
    }
  }

  @override
  Future<ActividadCatalogo> listarOpcionesActividad({
    required String workerPublicId,
  }) async {
    final url = ApiConfig.parcelasGetUrl;
    final data = await _consultarCatalogo(url, workerPublicId);
    final filas = _readParcelasList(data);
    if (filas == null) {
      throw const FormatException('El servidor no devolvió las parcelas.');
    }
    final parcelas = <String, ParcelaActividad>{};
    for (final fila in filas) {
      if (fila is! Map) throw const FormatException('Parcela inválida.');
      final id =
          (fila['publicId'] ?? fila['public_id'])?.toString().trim() ?? '';
      final nombre = fila['nombre']?.toString().trim() ?? '';
      if (id.isEmpty || nombre.isEmpty) {
        throw const FormatException(
          'La parcela no tiene nombre o identificador.',
        );
      }
      final asignados = _equipoParcela(fila);
      parcelas[id] = ParcelaActividad(
        publicId: id,
        nombre: nombre,
        responsablesPublicIds: asignados
            ?.map((persona) => persona.publicId)
            .toSet(),
        ciclos: _ciclosFrom(fila['ciclos']),
      );
    }
    final empleados = _trabajadoresAsignablesUrl == url
        ? _empleadosFrom(data)
        : await listarAsignables(workerPublicId: workerPublicId);
    return ActividadCatalogo(
      parcelas: parcelas.values.toList(growable: false)
        ..sort(
          (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
        ),
      empleados: empleados,
    );
  }

  List<CicloActividad>? _ciclosFrom(Object? valores) {
    if (valores is! List) return null;
    final ciclos = <String, CicloActividad>{};
    for (final valor in valores.whereType<Map>()) {
      final id =
          (valor['publicId'] ?? valor['public_id'])?.toString().trim() ?? '';
      final nombre = valor['nombre']?.toString().trim() ?? '';
      if (id.isNotEmpty && nombre.isNotEmpty) {
        ciclos[id] = CicloActividad(
          publicId: id,
          nombre: nombre,
          estado: valor['estado']?.toString().trim().toLowerCase() ?? '',
        );
      }
    }
    return ciclos.values.toList(growable: false);
  }

  Future<Map<String, Object?>> _consultarCatalogo(
    Uri url,
    String workerPublicId,
  ) async {
    final workerId = workerPublicId.trim();
    if (workerId.isEmpty) {
      throw const _SesionParcelasNoVigente();
    }

    final response = await _solicitarParcelas(url, workerId);
    if (response.statusCode == 401) throw const _SesionParcelasNoVigente();
    if (response.statusCode == 403) {
      throw const CatalogoAsignablesException(
        'El servidor rechazó el acceso al catálogo de personal (HTTP 403).',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CatalogoAsignablesException(
        'No se pudo consultar el catálogo de personal (HTTP ${response.statusCode}).',
      );
    }
    final data = ApiResponseParser.decodeObject(
      ApiResponseParser.decodeBody(response.bodyBytes),
    );
    if (ApiResponseParser.backendSuccess(data) == false) {
      throw const CatalogoAsignablesException(
        'El servidor rechazó la consulta del catálogo de personal.',
      );
    }
    if (data.isEmpty) {
      throw const CatalogoAsignablesException(
        'El servidor devolvió una respuesta sin el catálogo de personal.',
      );
    }
    if (!_respuestaDelTrabajador(data, workerId)) {
      throw const CatalogoAsignablesException(
        'El servidor devolvió cuentas para otra sesión.',
      );
    }
    final worker = data['worker'];
    if (worker is Map) {
      final role = worker['role']?.toString().trim().toLowerCase();
      if (role != null && role != 'administrador') {
        throw const CatalogoAsignablesException(
          'Solo un administrador puede consultar las cuentas asignables.',
        );
      }
    }
    return data;
  }

  List<TrabajadorAsignable> _empleadosFrom(Map<String, Object?> data) {
    final filas = data['empleados'] ?? data['trabajadores'];
    if (filas is! List) {
      throw const CatalogoAsignablesException(
        'El servidor no incluyó la lista de empleados en el catálogo.',
      );
    }
    final cuentas = <String, TrabajadorAsignable>{};
    for (final fila in filas) {
      if (fila is! Map) {
        throw const CatalogoAsignablesException(
          'El servidor devolvió una cuenta con un formato inválido.',
        );
      }
      final rol = (fila['role'] ?? fila['rol'])
          ?.toString()
          .trim()
          .toLowerCase();
      if (rol != 'trabajador' && rol != 'supervisor') continue;
      final publicId =
          (fila['publicId'] ?? fila['trabajadorPublicId'])
              ?.toString()
              .trim()
              .toLowerCase() ??
          '';
      final fullName =
          (fila['fullName'] ?? fila['nombre'])?.toString().trim() ?? '';
      final nombre = fullName.isNotEmpty
          ? fullName
          : [fila['names'], fila['lastNames']]
                .whereType<String>()
                .map((parte) => parte.trim())
                .where((parte) => parte.isNotEmpty)
                .join(' ');
      final usuario = fila['username']?.toString().trim() ?? '';
      final correo = (fila['email'] ?? fila['correo'])?.toString().trim() ?? '';
      if (publicId.isEmpty ||
          (nombre.isEmpty && usuario.isEmpty && correo.isEmpty)) {
        throw const CatalogoAsignablesException(
          'Una cuenta del catálogo no incluye su identificador o nombre.',
        );
      }
      cuentas[publicId] = TrabajadorAsignable(
        publicId: publicId,
        nombre: nombre,
        correo: correo,
        rol: rol == 'supervisor' ? 'Supervisor' : 'Trabajador',
        usuario: usuario,
      );
    }
    return cuentas.values.toList(growable: false)..sort(
      (a, b) => a.nombreVisible.toLowerCase().compareTo(
        b.nombreVisible.toLowerCase(),
      ),
    );
  }

  Future<http.Response> _solicitarParcelas(
    Uri url,
    String workerPublicId, {
    AuthenticatedUser? usuario,
  }) {
    final credencial = credencialParaTrabajador(
      _sesionActual ?? (usuario == null ? null : () => usuario),
      workerPublicId,
    );
    if (!credencial.vigente) throw const _SesionParcelasNoVigente();
    final rutaAutenticada = ApiConfig.parcelasGetUrl;
    final autorizacion =
        url.origin == rutaAutenticada.origin && url.path == rutaAutenticada.path
        ? credencial.autorizacion
        : null;
    return _client
        .get(
          url.replace(
            queryParameters: {
              ...url.queryParameters,
              'trabajador_public_id': workerPublicId,
            },
          ),
          headers: {
            'Accept': 'application/json',
            'ngrok-skip-browser-warning': 'true',
            'Authorization': ?autorizacion,
          },
        )
        .timeout(timeout);
  }

  @override
  Future<String?> actualizarContactos(AuthenticatedUser usuario) async {
    final workerId = usuario.workerPublicId.trim();
    if (workerId.isEmpty) {
      return 'Vuelve a iniciar sesión para consultar tus contactos.';
    }

    try {
      final respuesta = await _solicitarParcelas(
        ApiConfig.parcelasGetUrl,
        workerId,
        usuario: usuario,
      );
      final estado = respuesta.statusCode;
      if (estado == 401) {
        return 'Vuelve a iniciar sesión con internet para actualizar los contactos (HTTP 401).';
      }
      if (estado == 403) {
        return 'El servidor rechazó el acceso a contactos (HTTP $estado).';
      }
      if (estado < 200 || estado >= 300) {
        return 'El servidor devolvió un error al consultar contactos (HTTP $estado).';
      }
      final cuerpo = ApiResponseParser.decodeBody(respuesta.bodyBytes).trim();
      final datos = ApiResponseParser.decodeObject(cuerpo);
      final worker = datos['worker'];
      if (ApiResponseParser.backendSuccess(datos) == false || worker is! Map) {
        return 'El servidor no devolvió una respuesta válida de contactos.';
      }
      if (!_respuestaDelTrabajador(datos, workerId) ||
          _normalizar(worker['userPublicId']) !=
              _normalizar(usuario.publicId) ||
          _normalizar(worker['role']) != _normalizar(usuario.role)) {
        return 'La cuenta devuelta por el servidor no coincide con tu sesión.';
      }
      try {
        final guardado = await _contactosChatLocal.guardarDirectorio(datos);
        return guardado
            ? null
            : 'El servidor no incluyó tu lista de contactos.';
      } on Exception {
        return 'No se pudieron guardar los contactos en el teléfono.';
      }
    } on _SesionParcelasNoVigente {
      return 'Vuelve a iniciar sesión para consultar tus contactos.';
    } on TimeoutException {
      return 'El servidor tardó demasiado en responder.';
    } on SocketException {
      return 'No se pudo conectar. Comprueba tu conexión a internet.';
    } on http.ClientException {
      return 'No se pudo conectar con el servidor de AgroVida.';
    }
  }

  String _normalizar(Object? valor) =>
      valor?.toString().trim().toLowerCase() ?? '';

  @override
  Future<ParcelasListadoResult> listar({required String workerPublicId}) async {
    final normalizedWorkerId = workerPublicId.trim();
    if (normalizedWorkerId.isEmpty) {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'Vuelve a iniciar sesión para consultar las parcelas.',
      );
    }

    try {
      final response = await _solicitarParcelas(
        ApiConfig.parcelasGetUrl,
        normalizedWorkerId,
      );
      if (response.statusCode == 401) {
        return const ParcelasListadoResult(
          isSuccess: false,
          message:
              'Vuelve a iniciar sesión con internet para actualizar las parcelas.',
        );
      }
      final status = response.statusCode;
      if (status < 200 || status >= 300) {
        final mensaje = status == 403
            ? 'El servidor rechazó el acceso a las parcelas (HTTP 403).'
            : 'El servidor no pudo consultar las parcelas (HTTP $status).';
        return ParcelasListadoResult(isSuccess: false, message: mensaje);
      }
      final body = ApiResponseParser.decodeBody(response.bodyBytes).trim();
      if (ApiResponseParser.looksLikeHtml(body)) {
        return const ParcelasListadoResult(
          isSuccess: false,
          message: 'El servidor no devolvió la lista de parcelas.',
        );
      }
      final decoded = jsonDecode(body);
      final data = decoded is Map
          ? Map<String, Object?>.from(decoded)
          : const <String, Object?>{};
      if (ApiResponseParser.backendSuccess(data) == false) {
        return const ParcelasListadoResult(
          isSuccess: false,
          message: 'El servidor no pudo consultar las parcelas.',
        );
      }

      if (!_respuestaDelTrabajador(data, normalizedWorkerId)) {
        return const ParcelasListadoResult(
          isSuccess: false,
          message: 'El servidor devolvió parcelas para otra cuenta.',
        );
      }

      try {
        await _contactosChatLocal.guardarDirectorio(data);
      } on Exception {
        // La copia local de contactos es independiente de las parcelas.
      }

      final rawParcelas = decoded is List ? decoded : _readParcelasList(data);
      if (rawParcelas == null) throw const FormatException();
      final directorio = <String, AsignadoParcela>{};
      final empleados = data['empleados'] ?? data['trabajadores'];
      if (empleados is List) {
        for (final fila in empleados.whereType<Map>()) {
          final empleado = AsignadoParcela.fromJson(fila);
          if (empleado != null) directorio[empleado.publicId] = empleado;
        }
      }
      final parcelas = <Terreno>[];
      for (final rawParcela in rawParcelas) {
        if (rawParcela is! Map) throw const FormatException();
        final parcela = _terrenoFromBackend(
          Map<String, Object?>.from(rawParcela),
          fallbackWorkerPublicId: normalizedWorkerId,
          directorio: directorio,
        );
        if (parcela == null) throw const FormatException();
        parcelas.add(parcela);
      }
      return ParcelasListadoResult(
        isSuccess: true,
        parcelas: List.unmodifiable(parcelas),
        message: ApiResponseParser.messageFrom(data, ''),
      );
    } on _SesionParcelasNoVigente {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'Vuelve a iniciar sesión para consultar las parcelas.',
      );
    } on TimeoutException {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'El servidor tardó demasiado en consultar las parcelas.',
      );
    } on SocketException {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'Sin conexión. Se mostrarán las parcelas guardadas.',
      );
    } on http.ClientException {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'No se pudo conectar con el servidor de parcelas.',
      );
    } on FormatException {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'El servidor devolvió una lista de parcelas no válida.',
      );
    }
  }

  bool _respuestaDelTrabajador(Map<String, Object?> data, String workerId) {
    final worker = data['worker'];
    return worker is! Map ||
        _normalizar(worker['publicId']) == _normalizar(workerId);
  }

  @override
  Future<ParcelaResult> crear({
    required String workerPublicId,
    required Terreno terreno,
    List<String> trabajadoresPublicIds = const [],
  }) async {
    if (workerPublicId.trim().isEmpty) {
      return const ParcelaResult(
        isSuccess: false,
        message: 'Vuelve a iniciar sesión para registrar la parcela.',
      );
    }

    final seleccionados = _normalizarTrabajadores(trabajadoresPublicIds);
    final resultado = await _post(
      _crearPayload(workerPublicId, terreno, seleccionados),
      workerPublicId: workerPublicId,
      successMessage: 'Parcela registrada correctamente.',
      failureMessage:
          'El servidor no pudo registrar la parcela. Inténtalo nuevamente.',
      timeoutMessage: 'El servidor tardó demasiado en registrar la parcela.',
    );
    if (!resultado.isSuccess ||
        resultado.parcelaPublicId.isEmpty ||
        seleccionados.isEmpty) {
      return resultado;
    }

    final parcela = resultado.data['parcela'];
    final confirmados = parcela is Map
        ? parcela['trabajadoresAsignados']
        : null;
    final esperados = seleccionados.length;
    final mensaje = switch (confirmados) {
      int valor when valor == esperados =>
        valor == 1
            ? 'Parcela registrada y asignada a 1 persona.'
            : 'Parcela registrada y asignada a $valor personas.',
      int valor when valor >= 0 && valor < esperados =>
        'Parcela registrada. El servidor confirmó $valor de $esperados asignaciones.',
      _ => 'Parcela registrada. El servidor no confirmó las asignaciones.',
    };
    return ParcelaResult(
      isSuccess: true,
      message: mensaje,
      parcelaPublicId: resultado.parcelaPublicId,
      data: resultado.data,
    );
  }

  @override
  Future<ParcelaResult> agregarPersonal({
    required String workerPublicId,
    required String parcelaPublicId,
    required List<String> trabajadoresPublicIds,
  }) async {
    final parcelaId = parcelaPublicId.trim();
    final seleccionados = _normalizarTrabajadores(trabajadoresPublicIds);
    if (workerPublicId.trim().isEmpty || parcelaId.isEmpty) {
      return const ParcelaResult(
        isSuccess: false,
        message: 'La sesión y la parcela deben estar identificadas.',
      );
    }
    if (seleccionados.isEmpty) {
      return const ParcelaResult(
        isSuccess: false,
        message: 'Selecciona al menos una persona.',
      );
    }
    final resultado = await _post(
      {
        'accion': 'agregar_asignados',
        'trabajador_public_id': workerPublicId.trim(),
        'parcela_public_id': parcelaId,
        'trabajadores_public_ids': seleccionados,
      },
      workerPublicId: workerPublicId,
      successMessage: 'Personal agregado a la parcela.',
      failureMessage: 'El servidor no pudo agregar el personal.',
      timeoutMessage: 'El servidor tardó demasiado en confirmar la asignación.',
    );
    if (!resultado.isSuccess) return resultado;
    if (ApiResponseParser.backendSuccess(resultado.data) != true) {
      return const ParcelaResult(
        isSuccess: false,
        message: 'El servidor no confirmó las asignaciones.',
      );
    }
    if (resultado.parcelaPublicId.isNotEmpty &&
        resultado.parcelaPublicId.toLowerCase() != parcelaId.toLowerCase()) {
      return const ParcelaResult(
        isSuccess: false,
        message: 'La respuesta del servidor corresponde a otra parcela.',
      );
    }
    return resultado;
  }

  List<String> _normalizarTrabajadores(List<String> ids) => {
    for (final id in ids)
      if (id.trim().isNotEmpty) id.trim().toLowerCase(),
  }.toList(growable: false);

  @override
  Future<ParcelaResult> editar({
    required String workerPublicId,
    required String parcelaPublicId,
    required Terreno terreno,
  }) {
    if (workerPublicId.trim().isEmpty) {
      return Future.value(
        const ParcelaResult(
          isSuccess: false,
          message: 'Vuelve a iniciar sesión para editar la parcela.',
        ),
      );
    }
    if (parcelaPublicId.trim().isEmpty) {
      return Future.value(
        const ParcelaResult(
          isSuccess: false,
          message:
              'Esta parcela no tiene el identificador del servidor y no se puede editar todavía.',
        ),
      );
    }

    return _post(
      _editarPayload(workerPublicId, parcelaPublicId, terreno),
      workerPublicId: workerPublicId,
      successMessage: 'Parcela actualizada correctamente.',
      failureMessage:
          'El servidor no pudo actualizar la parcela. Inténtalo nuevamente.',
      timeoutMessage: 'El servidor tardó demasiado en actualizar la parcela.',
    );
  }

  @override
  Future<ParcelaResult> eliminar({
    required String workerPublicId,
    required String parcelaPublicId,
  }) {
    if (workerPublicId.trim().isEmpty) {
      return Future.value(
        const ParcelaResult(
          isSuccess: false,
          message: 'Vuelve a iniciar sesión para eliminar la parcela.',
        ),
      );
    }
    if (parcelaPublicId.trim().isEmpty) {
      return Future.value(
        const ParcelaResult(
          isSuccess: false,
          message:
              'Esta parcela no tiene el identificador del servidor y no se puede eliminar todavía.',
        ),
      );
    }

    return _post(
      {
        'accion': 'eliminar',
        'trabajador_public_id': workerPublicId.trim(),
        'parcela_public_id': parcelaPublicId.trim(),
      },
      workerPublicId: workerPublicId,
      successMessage: 'Parcela eliminada correctamente.',
      failureMessage:
          'El servidor no pudo eliminar la parcela. Inténtalo nuevamente.',
      timeoutMessage: 'El servidor tardó demasiado en eliminar la parcela.',
    );
  }

  Future<ParcelaResult> _post(
    Map<String, Object?> payload, {
    required String workerPublicId,
    required String successMessage,
    required String failureMessage,
    required String timeoutMessage,
  }) async {
    final credencial = credencialParaTrabajador(_sesionActual, workerPublicId);
    if (!credencial.vigente) {
      return const ParcelaResult(
        isSuccess: false,
        message: 'Vuelve a iniciar sesión para modificar la parcela.',
      );
    }
    try {
      final response = await _client
          .post(
            ApiConfig.parcelasUrl,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=UTF-8',
              'ngrok-skip-browser-warning': 'true',
              'Authorization': ?credencial.autorizacion,
            },
            body: jsonEncode(payload),
          )
          .timeout(timeout);

      if (response.statusCode == 401) {
        return const ParcelaResult(
          isSuccess: false,
          message: 'Vuelve a iniciar sesión para modificar la parcela.',
          reintentable: true,
        );
      }
      final body = ApiResponseParser.decodeBody(response.bodyBytes).trim();
      final data = ApiResponseParser.decodeObject(body);
      final message = ApiResponseParser.messageFrom(data, body);
      final statusIsSuccess =
          response.statusCode >= 200 && response.statusCode < 300;
      final backendSuccess = ApiResponseParser.backendSuccess(data);

      if (statusIsSuccess &&
          backendSuccess != false &&
          !ApiResponseParser.looksLikeHtml(body)) {
        return ParcelaResult(
          isSuccess: true,
          message: message ?? successMessage,
          data: data,
          parcelaPublicId: _parcelaPublicIdFrom(data),
          confirmacionPendiente:
              backendSuccess != true && _parcelaPublicIdFrom(data).isEmpty,
        );
      }

      final estado = response.statusCode;
      final upstreamInaccesible = const {
        'ERR_NGROK_3200',
        'ERR_NGROK_8012',
      }.contains(response.headers['ngrok-error-code']);
      return ParcelaResult(
        isSuccess: false,
        message: message ?? failureMessage,
        data: data,
        parcelaPublicId: _parcelaPublicIdFrom(data),
        reintentable: upstreamInaccesible || estado == 429,
        confirmacionPendiente:
            !upstreamInaccesible &&
            (estado >= 500 ||
                estado == 408 ||
                (statusIsSuccess && backendSuccess != false)),
      );
    } on TimeoutException {
      return ParcelaResult(
        isSuccess: false,
        message: timeoutMessage,
        confirmacionPendiente: true,
      );
    } on SocketException {
      return const ParcelaResult(
        isSuccess: false,
        message: 'No hay conexión con el servidor.',
        confirmacionPendiente: true,
      );
    } on http.ClientException {
      return const ParcelaResult(
        isSuccess: false,
        message: 'No se pudo conectar con el servidor.',
        confirmacionPendiente: true,
      );
    } on FormatException {
      return const ParcelaResult(
        isSuccess: false,
        message: 'El servidor devolvió una respuesta no válida.',
        confirmacionPendiente: true,
      );
    }
  }

  String _parcelaPublicIdFrom(Map<String, Object?> data) {
    String read(Map<Object?, Object?> source, List<String> keys) {
      for (final key in keys) {
        final value = source[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    final direct = read(data, const ['parcela_public_id', 'parcelaPublicId']);
    if (direct.isNotEmpty) return direct;

    for (final containerKey in const ['parcela', 'data', 'resultado']) {
      final rawContainer = data[containerKey];
      if (rawContainer is! Map) continue;
      final nested = read(rawContainer, const [
        'parcela_public_id',
        'parcelaPublicId',
        'public_id',
        'publicId',
      ]);
      if (nested.isNotEmpty) return nested;

      final rawParcela = rawContainer['parcela'];
      if (rawParcela is Map) {
        final nestedParcela = read(rawParcela, const [
          'parcela_public_id',
          'parcelaPublicId',
          'public_id',
          'publicId',
        ]);
        if (nestedParcela.isNotEmpty) return nestedParcela;
      }
    }
    return '';
  }

  Map<String, Object?> _crearPayload(
    String workerPublicId,
    Terreno terreno,
    List<String> trabajadoresPublicIds,
  ) {
    final puntos = terreno.limite.isNotEmpty
        ? terreno.limite
        : [PuntoBorde(latitud: terreno.latitud, longitud: terreno.longitud)];

    return {
      'accion': 'crear',
      'trabajador_public_id': workerPublicId.trim(),
      'finca': {
        'nombre': terreno.fincaNombre,
        'propietario': terreno.propietario,
        'descripcion': terreno.fincaDescripcion,
      },
      'parcela': {
        'nombre': terreno.nombre,
        'descripcion': terreno.descripcion,
        'trabajadores_public_ids': trabajadoresPublicIds,
        'puntos': [
          for (final punto in puntos)
            {'latitud': punto.latitud, 'longitud': punto.longitud},
        ],
      },
    };
  }

  Map<String, Object?> _editarPayload(
    String workerPublicId,
    String parcelaPublicId,
    Terreno terreno,
  ) {
    final puntos = terreno.limite.isNotEmpty
        ? terreno.limite
        : [PuntoBorde(latitud: terreno.latitud, longitud: terreno.longitud)];

    return {
      'accion': 'editar',
      'trabajador_public_id': workerPublicId.trim(),
      'parcela_public_id': parcelaPublicId.trim(),
      'parcela': {
        'nombre': terreno.nombre,
        'descripcion': terreno.descripcion,
        'puntos': [
          for (final punto in puntos)
            {'latitud': punto.latitud, 'longitud': punto.longitud},
        ],
      },
    };
  }

  List<Object?>? _readParcelasList(Map<String, Object?> data) {
    for (final key in const ['parcelas', 'data', 'resultado']) {
      final value = data[key];
      if (value is List) return value;
      if (value is Map) {
        final nested = value['parcelas'];
        if (nested is List) return nested;
      }
    }
    return null;
  }

  Terreno? _terrenoFromBackend(
    Map<String, Object?> data, {
    required String fallbackWorkerPublicId,
    required Map<String, AsignadoParcela> directorio,
  }) {
    String read(Map<String, Object?> source, List<String> keys) {
      for (final key in keys) {
        final value = source[key]?.toString().trim() ?? '';
        if (value.isNotEmpty && value.toLowerCase() != 'null') return value;
      }
      return '';
    }

    final publicId = read(data, const [
      'publicId',
      'public_id',
      'parcelaPublicId',
      'parcela_public_id',
    ]);
    if (publicId.isEmpty) return null;

    final rawFinca = data['finca'];
    final finca = rawFinca is Map
        ? rawFinca.map((key, value) => MapEntry(key.toString(), value))
        : const <String, Object?>{};
    final rawPuntos = data['puntos'];
    final orderedPoints = <({int orden, PuntoBorde punto})>[];
    if (rawPuntos is List) {
      for (var index = 0; index < rawPuntos.length; index++) {
        final rawPoint = rawPuntos[index];
        if (rawPoint is! Map) continue;
        final point = rawPoint.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final latitude = _asDouble(point['latitud'] ?? point['latitude']);
        final longitude = _asDouble(point['longitud'] ?? point['longitude']);
        if (latitude == null || longitude == null) continue;
        orderedPoints.add((
          orden: _asInt(point['orden']) ?? index + 1,
          punto: PuntoBorde(latitud: latitude, longitud: longitude),
        ));
      }
    }
    orderedPoints.sort((first, second) => first.orden.compareTo(second.orden));
    final points = orderedPoints.map((entry) => entry.punto).toList();
    final centerLatitude = points.isEmpty
        ? _asDouble(data['latitud'] ?? data['latitude']) ?? 0
        : points.fold<double>(0, (sum, point) => sum + point.latitud) /
              points.length;
    final centerLongitude = points.isEmpty
        ? _asDouble(data['longitud'] ?? data['longitude']) ?? 0
        : points.fold<double>(0, (sum, point) => sum + point.longitud) /
              points.length;
    final createdAtText = read(data, const [
      'createdAt',
      'created_at',
      'fechaCreacion',
      'fecha_creacion',
    ]);
    final creador = data['creador'];
    final ciclos = _ciclosFrom(data['ciclos']);
    final tieneCicloActivo = switch (ciclos) {
      null => null,
      _ when ciclos.any((ciclo) => ciclo.estado == 'activo') => true,
      _ when ciclos.any((ciclo) => ciclo.estado.isEmpty) => null,
      _ => false,
    };

    return Terreno(
      parcelaPublicId: publicId,
      // La consulta pertenece a la sesión actual. No confiamos en un UUID
      // distinto dentro de un elemento para evitar mezclar cuentas localmente.
      trabajadorPublicId: fallbackWorkerPublicId.trim().toLowerCase(),
      trabajadoresAsignados: _equipoParcela(data, directorio: directorio),
      tieneCicloActivo: tieneCicloActivo,
      creador: creador is Map ? AsignadoParcela.fromJson(creador) : null,
      creadoPorUsuarioPublicId: ContactoChat.normalizarId(data['creadoPor']),
      nombre: read(data, const ['nombre', 'name']),
      descripcion: read(data, const ['descripcion', 'description']),
      propietario: read(finca, const ['propietario', 'owner']),
      fincaNombre: read(finca, const ['nombre', 'name']),
      fincaDescripcion: read(finca, const ['descripcion', 'description']),
      latitud: centerLatitude,
      longitud: centerLongitude,
      creadoEn:
          DateTime.tryParse(createdAtText.replaceFirst(' ', 'T')) ??
          DateTime.now(),
      limite: List.unmodifiable(points),
    );
  }

  List<AsignadoParcela>? _equipoParcela(
    Map<Object?, Object?> parcela, {
    Map<String, AsignadoParcela> directorio = const {},
  }) {
    final listas = [
      parcela['trabajadoresAsignados'],
      parcela['trabajadores_asignados'],
      parcela['trabajadores'],
      parcela['trabajadoresPublicIds'],
      parcela['trabajadores_public_ids'],
    ];
    final filas = listas.whereType<List>().firstOrNull;
    if (filas == null) return null;

    final equipo = <String, AsignadoParcela>{};
    for (final fila in filas) {
      final persona = switch (fila) {
        Map fila => AsignadoParcela.fromJson(fila),
        String id when id.trim().isNotEmpty => AsignadoParcela(
          publicId: id.trim().toLowerCase(),
        ),
        _ => null,
      };
      if (persona == null) continue;
      final empleado = equipo[persona.publicId] ?? directorio[persona.publicId];
      equipo[persona.publicId] = AsignadoParcela(
        publicId: persona.publicId,
        nombre: persona.nombre.isEmpty
            ? empleado?.nombre ?? ''
            : persona.nombre,
        rol: persona.rol.isEmpty ? empleado?.rol ?? '' : persona.rol,
      );
    }
    return List.unmodifiable(equipo.values);
  }

  double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  int? _asInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
  }
}
