import 'dart:convert';
import 'dart:io';

import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/data/chat_local_repository.dart';
import 'package:agrovida_movil/data/chat_parcela_api.dart';
import 'package:agrovida_movil/models/asignado_parcela.dart';
import 'package:agrovida_movil/models/chat_local.dart';
import 'package:agrovida_movil/models/observacion_campo.dart';
import 'package:agrovida_movil/models/terreno.dart';
import 'package:agrovida_movil/state/chat_parcelas_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _parcela = '550e8400-e29b-41d4-a716-446655440000';
const _trabajador = '6983ec21-28de-48a8-b7fd-a86994a5d624';
const _admin = '09a6f116-9ab5-4d0c-b25a-dbd0c0d040c4';
const _adminTrabajador = 'a4f3ccaa-9cb7-466a-be23-f6da91e6ca35';
const _supervisor = 'e34ac890-99ff-493d-a498-6ab6608e14c7';
const _idCercano = 'c989fe30-591c-4556-a06e-9125d9c26e7b';

const _usuario = AuthenticatedUser(
  publicId: '1edce3a4-bacb-440c-9057-8aa4b7b12008',
  workerPublicId: _trabajador,
  accessToken: 'token-para-pruebas',
  username: 'maria',
  email: '',
  names: 'María',
  lastNames: 'Pérez',
  role: 'Trabajador',
);

AuthenticatedUser _usuarioConRol(String rol) => AuthenticatedUser(
  publicId: _usuario.publicId,
  workerPublicId: _usuario.workerPublicId,
  accessToken: _usuario.accessToken,
  username: _usuario.username,
  email: _usuario.email,
  names: _usuario.names,
  lastNames: _usuario.lastNames,
  role: rol,
);

void main() {
  test(
    'las cuentas sin permiso conservan observaciones pendientes y sincronizan el chat',
    () async {
      final temporal = await Directory.systemTemp.createTemp(
        'agrovida_rol_obs_',
      );
      addTearDown(() => temporal.delete(recursive: true));
      final local = ChatLocalRepository(
        parcelaPublicId: _parcela,
        directorio: () async => temporal,
      );
      const destinatario = ContactoChat(publicId: _admin, nombre: 'Lucía');
      final observaciones = await local.guardarObservacion(
        cuentaPublicId: _trabajador,
        destinatarios: const [destinatario],
        observacion: const ObservacionCampo(
          parcelaPublicId: _parcela,
          titulo: 'Observación anterior',
          texto: 'Revisar el sector norte.',
          categoria: CategoriaObservacionCampo.general,
          requiereAtencion: false,
        ),
      );
      await local.guardarGrupo(
        cuentaPublicId: _trabajador,
        destinatarios: const [destinatario],
        texto: 'Mensaje de texto',
      );
      final rutas = <String>[];
      final cliente = MockClient((peticion) async {
        final ruta = peticion.url.pathSegments.last;
        rutas.add(ruta);
        if (ruta == 'MobileMessage.php') return http.Response('Not found', 404);
        return _respuesta({
          'success': true,
          'parcelPublicId': _parcela,
          'messages': [],
        });
      });
      addTearDown(cliente.close);

      for (final rol in ['Trabajador', 'Administrador']) {
        final usuario = _usuarioConRol(rol);
        final api = ChatParcelaApi(client: cliente);
        final sincronizacion = ChatParcelasSync(
          usuario: usuario,
          api: api,
          terrenos: () => [_terreno()],
          crearRepositorio: (_) => local,
        );
        addTearDown(sincronizacion.dispose);
        await expectLater(
          api.enviar(
            usuario: usuario,
            parcelaPublicId: _parcela,
            mensaje: observaciones.single,
          ),
          throwsA(
            isA<ChatParcelaApiException>().having(
              (error) => error.estado,
              'estado',
              403,
            ),
          ),
        );
        await sincronizacion.abrir(_parcela);
        expect(rutas, ['MobileMessage.php', 'MobileGetMessage.php']);
        rutas.clear();
      }
      expect(await local.pendientesServidor(_trabajador), hasLength(2));
    },
  );

  test(
    'el 404 de texto conserva los pendientes y deja enviar observaciones y leer el chat',
    () async {
      final temporal = await Directory.systemTemp.createTemp(
        'agrovida_chat_rutas_',
      );
      addTearDown(() => temporal.delete(recursive: true));
      final local = ChatLocalRepository(
        parcelaPublicId: _parcela,
        directorio: () async => temporal,
      );
      const destinatario = ContactoChat(
        publicId: _admin,
        nombre: 'Lucía Ramos',
      );
      const observacion = ObservacionCampo(
        parcelaPublicId: _parcela,
        titulo: 'Observación de campo',
        texto: 'Revisar el sector norte.',
        categoria: CategoriaObservacionCampo.general,
        requiereAtencion: false,
      );
      for (final texto in ['Mensaje 1', 'Mensaje 2']) {
        await local.guardarGrupo(
          cuentaPublicId: _trabajador,
          destinatarios: [destinatario],
          texto: texto,
        );
      }
      final guardados = await local.guardarObservacion(
        cuentaPublicId: _trabajador,
        destinatarios: [destinatario],
        observacion: observacion,
      );
      final rutas = <String>[];
      final cliente = MockClient((peticion) async {
        final ruta = peticion.url.pathSegments.last;
        rutas.add(ruta);
        if (ruta == 'MobileMessage.php') {
          return http.Response('<html>Not found</html>', 404);
        }
        if (ruta == 'MobileGetMessage.php') {
          return _respuesta({
            'success': true,
            'parcelPublicId': _parcela,
            'messages': [],
          });
        }
        expect(ruta, 'MobileObservation.php');
        return _respuesta({
          'success': true,
          'data': {
            'message': {
              ..._fila(
                id: '6050e660-c43e-4bbd-87db-8d50c387a727',
                cliente: guardados.single.clientPublicId,
                texto: '',
                usuarioId: _usuario.publicId,
                trabajadorId: _trabajador,
                nombre: 'María Pérez',
              ),
              'type': 'OBSERVACION',
              'text': null,
            },
            'observation': {
              'publicId': 'ab79b274-02a2-4c82-aad7-b6459dd88880',
              'title': observacion.titulo,
              'text': observacion.texto,
              'category': 'GENERAL',
              'requiresAttention': false,
              'status': 'NUEVA',
              'observedAt': '2026-12-08T20:56:31-06:00',
            },
          },
        });
      });
      addTearDown(cliente.close);
      final sincronizacion = ChatParcelasSync(
        usuario: _usuarioConRol('Supervisor'),
        api: ChatParcelaApi(client: cliente),
        terrenos: () => [_terreno()],
        crearRepositorio: (_) => local,
      );
      addTearDown(sincronizacion.dispose);

      await sincronizacion.abrir(_parcela);
      expect(rutas, [
        'MobileMessage.php',
        'MobileObservation.php',
        'MobileGetMessage.php',
      ]);
      expect(
        (await local.pendientesServidor(
          _trabajador,
        )).map((mensaje) => mensaje.texto),
        ['Mensaje 1', 'Mensaje 2'],
      );
      final tarjeta = (await local.listarGrupo(
        _trabajador,
      )).singleWhere((mensaje) => mensaje.observacion != null);
      expect(tarjeta.servidor?.observacion?.datos, observacion);
      expect(
        sincronizacion.aviso(_parcela),
        contains('Los mensajes siguen guardados'),
      );
    },
  );

  test(
    'sincroniza observaciones con el mismo UUID y conserva una sola tarjeta',
    () async {
      final temporal = await Directory.systemTemp.createTemp(
        'agrovida_observaciones_sync_',
      );
      addTearDown(() => temporal.delete(recursive: true));
      ChatLocalRepository abrirHistorial() => ChatLocalRepository(
        parcelaPublicId: _parcela,
        directorio: () async => temporal,
      );
      final local = abrirHistorial();
      const cuenta = ContactoChat(publicId: _trabajador, nombre: 'María Pérez');
      const administradora = ContactoChat(
        publicId: _adminTrabajador,
        nombre: 'Lucía Ramos',
      );
      const jefa = ContactoChat(publicId: _supervisor, nombre: 'Ana');
      const observacion = ObservacionCampo(
        parcelaPublicId: _parcela,
        titulo: 'Hojas con manchas',
        texto: 'Se observaron manchas en el sector norte.',
        categoria: CategoriaObservacionCampo.sanidad,
        requiereAtencion: true,
      );
      final envios = await local.guardarObservacion(
        cuentaPublicId: cuenta.publicId,
        destinatarios: [administradora, jefa],
        observacion: observacion,
      );
      final uuid = envios.first.clientPublicId;
      expect(envios.map((mensaje) => mensaje.clientPublicId), [uuid, uuid]);

      await local.guardarRecibido(
        cuenta: cuenta,
        contacto: administradora,
        mensaje: MensajeChat(
          clientPublicId: _idCercano,
          remitentePublicId: administradora.publicId,
          destinatario: cuenta,
          texto: observacion.texto,
          creadoEn: DateTime.utc(2026, 12, 8, 23),
          observacion: observacion,
        ),
      );

      final datosObservacion = {
        'publicId': 'ab79b274-02a2-4c82-aad7-b6459dd88880',
        'title': observacion.titulo,
        'text': observacion.texto,
        'category': 'SANIDAD',
        'requiresAttention': true,
        'status': 'NUEVA',
        'observedAt': '2026-12-08T20:56:31-06:00',
      };
      final mensajePost = {
        'publicId': '6050e660-c43e-4bbd-87db-8d50c387a727',
        'clientPublicId': uuid,
        'type': 'OBSERVACION',
        'sentAt': '2026-12-08T20:56:31-06:00',
        'sender': {
          'userPublicId': _usuario.publicId,
          'workerPublicId': cuenta.publicId,
          'fullName': cuenta.nombre,
        },
      };
      final intentos = <String>[];
      final cliente = MockClient((peticion) async {
        expect(
          peticion.headers['Authorization'],
          'Bearer ${_usuario.accessToken}',
        );
        if (peticion.method == 'POST') {
          expect(peticion.url.path, '/AgroVida/Mobile/MobileObservation.php');
          expect(
            peticion.headers['Content-Type'],
            startsWith('application/json'),
          );
          final payload = jsonDecode(peticion.body) as Map<String, Object?>;
          expect(payload, {...observacion.toJson(), 'client_public_id': uuid});
          intentos.add(payload['client_public_id']! as String);
          if (intentos.length == 1) {
            throw http.ClientException('Se perdió la respuesta');
          }
          return _respuesta({
            'success': true,
            'data': {
              'message': {
                ...mensajePost,
                if (intentos.length == 2) 'clientPublicId': _idCercano,
              },
              'observation': datosObservacion,
            },
          });
        }

        expect(peticion.method, 'GET');
        expect(peticion.url.path, '/AgroVida/Mobile/MobileGetMessage.php');
        return _respuesta({
          'success': true,
          'parcelPublicId': _parcela,
          'messages': [
            {...mensajePost, 'observation': null},
            {
              ...mensajePost,
              'text': null,
              'observation': {...datosObservacion, 'status': 'ATENDIDA'},
            },
            {
              ...mensajePost,
              'clientPublicId': _idCercano,
              'publicId': '3de0e660-c43e-4bbd-87db-8d50c387a727',
              'sender': {
                'userPublicId': _admin,
                'workerPublicId': _adminTrabajador,
                'fullName': administradora.nombre,
              },
              'text': null,
              'observation': {
                ...datosObservacion,
                'publicId': 'cceeb274-02a2-4c82-aad7-b6459dd88880',
              },
            },
            {
              ...mensajePost,
              'clientPublicId': '69891230-c43e-4bbd-87db-8d50c387a727',
              'publicId': '2de0e660-c43e-4bbd-87db-8d50c387a727',
              'text': null,
              'observation': {
                ...datosObservacion,
                'publicId': 'adddb274-02a2-4c82-aad7-b6459dd88880',
              },
            },
          ],
        });
      });
      addTearDown(cliente.close);
      var tieneCicloActivo = false;
      final sincronizacion = ChatParcelasSync(
        usuario: _usuarioConRol('Supervisor'),
        api: ChatParcelaApi(client: cliente),
        terrenos: () => [_terreno(tieneCicloActivo: tieneCicloActivo)],
        crearRepositorio: (_) => local,
      );
      addTearDown(sincronizacion.dispose);

      await sincronizacion.sincronizar();
      expect(intentos, isEmpty);
      expect(
        (await local.pendientesServidor(cuenta.publicId)).single.clientPublicId,
        uuid,
      );
      tieneCicloActivo = true;

      await sincronizacion.sincronizar();
      expect(
        (await local.pendientesServidor(cuenta.publicId)).single.clientPublicId,
        uuid,
      );
      expect(sincronizacion.aviso(_parcela), isNull);
      await sincronizacion.sincronizar();
      expect(
        (await local.pendientesServidor(cuenta.publicId)).single.clientPublicId,
        uuid,
      );
      expect(sincronizacion.aviso(_parcela), isNull);
      await sincronizacion.sincronizar();
      expect(await local.pendientesServidor(cuenta.publicId), isEmpty);
      expect(
        (await local.listarGrupo(cuenta.publicId))
            .singleWhere((item) => item.clientPublicId == uuid)
            .servidor
            ?.observacion
            ?.estado,
        'NUEVA',
      );

      await sincronizacion.abrir(_parcela);
      final historial = await abrirHistorial().listarGrupo(cuenta.publicId);
      expect(historial, hasLength(3));
      final propio = historial.singleWhere(
        (item) => item.clientPublicId == uuid,
      );
      final cercano = historial.singleWhere(
        (item) => item.clientPublicId == _idCercano,
      );
      expect(propio.enviosCercanos, hasLength(2));
      expect(propio.servidor?.publicId, mensajePost['publicId']);
      expect(
        propio.servidor?.observacion?.publicId,
        datosObservacion['publicId'],
      );
      expect(propio.servidor?.observacion?.estado, 'ATENDIDA');
      expect(
        propio.servidor?.observacion?.observadaEn,
        DateTime.utc(2026, 12, 9, 2, 56, 31),
      );
      expect(cercano.enviosCercanos, hasLength(1));
      expect(cercano.servidor?.remitenteUsuarioId, _admin);
      expect(
        historial.every((item) => item.observacion == observacion),
        isTrue,
      );
      expect(intentos, [uuid, uuid, uuid]);
    },
  );

  test(
    'reintenta el texto una vez por grupo y une mensajes cercanos con internet',
    () async {
      final temporal = await Directory.systemTemp.createTemp(
        'agrovida_chat_sync_',
      );
      addTearDown(() => temporal.delete(recursive: true));
      final local = ChatLocalRepository(
        parcelaPublicId: _parcela,
        directorio: () async => temporal,
      );
      const administradora = ContactoChat(
        publicId: _admin,
        nombre: 'Lucía Ramos',
      );
      const jefa = ContactoChat(publicId: _supervisor, nombre: 'Ana');
      const cuenta = ContactoChat(publicId: _trabajador, nombre: 'María Pérez');
      final salidas = await local.guardarGrupo(
        cuentaPublicId: cuenta.publicId,
        destinatarios: [administradora, jefa],
        texto: 'Revisé el sector norte.',
      );
      await local.guardarRecibido(
        cuenta: cuenta,
        contacto: administradora,
        mensaje: MensajeChat(
          clientPublicId: _idCercano,
          remitentePublicId: administradora.publicId,
          destinatario: cuenta,
          texto: 'Revisaré el sector sur.',
          creadoEn: DateTime.utc(2026, 12, 8, 4, 20),
        ),
      );

      final mensajePropio = _fila(
        id: '4e8b8d84-5d7e-4b9b-be70-50908728bb29',
        cliente: salidas.first.clientPublicId,
        texto: salidas.first.texto,
        usuarioId: _usuario.publicId,
        trabajadorId: cuenta.publicId,
        nombre: cuenta.nombre,
      );
      final mensajeRecibido = _fila(
        id: 'e9d2c0ad-7174-4c26-b9f4-6f3425f170e0',
        cliente: _idCercano,
        texto: 'Revisaré el sector sur.',
        usuarioId: _admin,
        trabajadorId: _adminTrabajador,
        nombre: administradora.nombre,
      );
      final intentoIds = <String>[];
      var consultas = 0;
      final cliente = MockClient((request) async {
        expect(
          request.headers['Authorization'],
          'Bearer ${_usuario.accessToken}',
        );
        if (request.method == 'POST') {
          expect(
            request.url.path,
            endsWith('/AgroVida/Mobile/MobileMessage.php'),
          );
          final contenido = jsonDecode(request.body) as Map<String, Object?>;
          expect(contenido, {
            'parcela_public_id': _parcela,
            'client_public_id': salidas.first.clientPublicId,
            'tipo': 'TEXTO',
            'texto': salidas.first.texto,
          });
          intentoIds.add(contenido['client_public_id']! as String);
          if (intentoIds.length == 1) throw http.ClientException('Sin red');
          return _respuesta({'success': true, 'data': mensajePropio});
        }
        consultas++;
        expect(request.method, 'GET');
        expect(
          request.url.path,
          endsWith('/AgroVida/Mobile/MobileGetMessage.php'),
        );
        expect(request.url.queryParameters, {'parcela_public_id': _parcela});
        return _respuesta({
          'success': true,
          'parcelPublicId': _parcela,
          'messages': [mensajePropio, mensajeRecibido],
        });
      });
      addTearDown(cliente.close);
      final sincronizacion = ChatParcelasSync(
        usuario: _usuario,
        api: ChatParcelaApi(client: cliente),
        terrenos: () => [_terreno()],
        crearRepositorio: (_) => local,
      );
      addTearDown(sincronizacion.dispose);

      await sincronizacion.sincronizar();
      expect(await local.pendientesServidor(cuenta.publicId), hasLength(1));
      await sincronizacion.sincronizar();
      expect(await local.pendientesServidor(cuenta.publicId), isEmpty);
      expect(intentoIds, [
        salidas.first.clientPublicId,
        salidas.first.clientPublicId,
      ]);
      expect(consultas, 0);

      await sincronizacion.abrir(_parcela);
      final reabierto = ChatLocalRepository(
        parcelaPublicId: _parcela,
        directorio: () async => temporal,
      );
      final historial = await reabierto.listarGrupo(cuenta.publicId);
      final propio = historial.singleWhere(
        (item) => item.esPropio(cuenta.publicId),
      );
      final remoto = historial.singleWhere(
        (item) => !item.esPropio(cuenta.publicId),
      );
      expect(historial, hasLength(2));
      expect(propio.enviosCercanos, hasLength(2));
      expect(remoto.enviosCercanos, hasLength(1));
      expect(remoto.servidor?.enviadoEn, DateTime.utc(2026, 12, 8, 4, 45, 31));
      expect(await reabierto.listarGrupo(_admin), isEmpty);
      expect(consultas, 1);
      expect(intentoIds, hasLength(2));
    },
  );
}

Terreno _terreno({bool tieneCicloActivo = true}) => Terreno(
  parcelaPublicId: _parcela,
  trabajadorPublicId: _trabajador,
  creadoPorUsuarioPublicId: _admin,
  tieneCicloActivo: tieneCicloActivo,
  trabajadoresAsignados: const [
    AsignadoParcela(
      publicId: _trabajador,
      nombre: 'María Pérez',
      rol: 'Trabajador',
    ),
    AsignadoParcela(publicId: _supervisor, nombre: 'Ana', rol: 'Supervisor'),
  ],
  nombre: 'Parcela de prueba',
  propietario: 'Finca de prueba',
  latitud: 14.63,
  longitud: -90.50,
  creadoEn: DateTime.utc(2026, 12, 7),
);

Map<String, Object?> _fila({
  required String id,
  required String cliente,
  required String texto,
  required String usuarioId,
  required String trabajadorId,
  required String nombre,
}) => {
  'publicId': id,
  'clientPublicId': cliente,
  'parcelPublicId': _parcela,
  'type': 'TEXTO',
  'text': texto,
  'sentAt': '2026-12-07T22:45:31-06:00',
  'sender': {
    'userPublicId': usuarioId,
    'workerPublicId': trabajadorId,
    'fullName': nombre,
  },
};

http.Response _respuesta(Map<String, Object?> datos) => http.Response(
  jsonEncode(datos),
  200,
  headers: {'Content-Type': 'application/json; charset=utf-8'},
);
