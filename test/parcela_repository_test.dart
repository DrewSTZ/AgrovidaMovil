import 'dart:convert';
import 'dart:io';

import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/data/contactos_chat_local.dart';
import 'package:agrovida_movil/data/parcela_repository.dart';
import 'package:agrovida_movil/models/terreno.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('actualiza los contactos aunque una parcela no pueda leerse', () async {
    final dir = await Directory.systemTemp.createTemp('agrovida-chat-');
    addTearDown(() => dir.delete(recursive: true));
    const usuario = AuthenticatedUser(
      publicId: 'd64bfccd-d5d7-4fc1-96a9-0eac7d56370a',
      workerPublicId: '41ec1496-2185-4eb4-a7e6-cefa43a449b1',
      accessToken:
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      username: 'usuario',
      email: '',
      names: 'Andree',
      lastNames: 'Sánchez',
      role: 'Trabajador',
    );
    const destino = '10d016a6-a6f5-4cad-97a1-fea690b635de';
    final catalogo = ContactosChatLocal(directorio: () async => dir);
    final datos = <String, Object?>{
      'success': true,
      'worker': {
        'publicId': usuario.workerPublicId,
        'userPublicId': usuario.publicId,
        'role': usuario.role,
      },
      'parcelas': [null],
      'contactosChat': [
        {'userPublicId': destino, 'fullName': 'Lucía Pérez'},
      ],
    };
    var statusCode = 200;
    final repository = HttpParcelaRepository(
      contactosChatLocal: catalogo,
      client: MockClient((request) async {
        expect(
          request.url.queryParameters['trabajador_public_id'],
          usuario.workerPublicId,
        );
        expect(
          request.headers['authorization'],
          'Bearer ${usuario.accessToken}',
        );
        return http.Response(jsonEncode(datos), statusCode);
      }),
    );

    expect(await repository.actualizarContactos(usuario), isNull);
    statusCode = 401;
    expect(await repository.actualizarContactos(usuario), contains('HTTP 401'));
    statusCode = 500;
    expect(await repository.actualizarContactos(usuario), contains('HTTP 500'));
    statusCode = 200;
    datos.remove('contactosChat');
    expect(
      await repository.actualizarContactos(usuario),
      contains('no incluyó'),
    );

    final contactos = await catalogo.leer(
      cuentaPublicId: usuario.publicId,
      rol: usuario.role,
    );
    expect(contactos!.single.publicId, destino);
  });

  test(
    'autentica consultas y cambios de parcelas con la sesión correspondiente',
    () async {
      const admin = AuthenticatedUser(
        workerPublicId: 'administrador-1',
        accessToken:
            '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        username: 'administrador',
        email: '',
        names: 'Elena',
        lastNames: 'García',
        role: 'Administrador',
      );
      final solicitudes = <http.Request>[];
      AuthenticatedUser? sesion = admin;
      final client = MockClient((request) async {
        solicitudes.add(request);
        return http.Response(
          jsonEncode({
            'success': true,
            'worker': {'publicId': admin.workerPublicId, 'role': admin.role},
            'parcelas': [],
            'empleados': [],
          }),
          200,
        );
      });
      final repository = HttpParcelaRepository(
        client: client,
        sesionActual: () => sesion,
      );

      expect(
        (await repository.listar(
          workerPublicId: admin.workerPublicId,
        )).isSuccess,
        isTrue,
      );
      await repository.listarAsignables(workerPublicId: admin.workerPublicId);
      await repository.listarOpcionesActividad(
        workerPublicId: admin.workerPublicId,
      );
      expect(
        solicitudes.map((request) => request.headers['authorization']),
        List.filled(3, 'Bearer ${admin.accessToken}'),
      );

      final terreno = Terreno(
        parcelaPublicId: 'parcela-1',
        nombre: 'Lote norte',
        propietario: 'Ana',
        latitud: 14.63,
        longitud: -90.50,
        creadoEn: DateTime(2026, 12, 8),
      );
      final registros = await Future.wait([
        repository.crear(
          workerPublicId: admin.workerPublicId,
          terreno: terreno,
        ),
        repository.editar(
          workerPublicId: admin.workerPublicId,
          parcelaPublicId: terreno.parcelaPublicId,
          terreno: terreno,
        ),
        repository.eliminar(
          workerPublicId: admin.workerPublicId,
          parcelaPublicId: terreno.parcelaPublicId,
        ),
        repository.agregarPersonal(
          workerPublicId: admin.workerPublicId,
          parcelaPublicId: terreno.parcelaPublicId,
          trabajadoresPublicIds: const [' Worker-2 ', 'worker-2', ''],
        ),
      ]);
      expect(registros.every((resultado) => resultado.isSuccess), isTrue);
      expect(
        solicitudes.skip(3).map((request) => request.headers['authorization']),
        List.filled(4, 'Bearer ${admin.accessToken}'),
      );
      final asignacion = solicitudes.singleWhere(
        (request) =>
            request.method == 'POST' &&
            jsonDecode(request.body)['accion'] == 'agregar_asignados',
      );
      expect(asignacion.url.path, endsWith('/MobileParcelas.php'));
      expect(jsonDecode(asignacion.body), {
        'accion': 'agregar_asignados',
        'trabajador_public_id': admin.workerPublicId,
        'parcela_public_id': terreno.parcelaPublicId,
        'trabajadores_public_ids': ['worker-2'],
      });

      final otraCuenta = await repository.editar(
        workerPublicId: 'otro-trabajador',
        parcelaPublicId: terreno.parcelaPublicId,
        terreno: terreno,
      );
      expect(otraCuenta.isSuccess, isFalse);
      sesion = null;
      expect(
        (await repository.listar(
          workerPublicId: admin.workerPublicId,
        )).isSuccess,
        isFalse,
      );
      expect(solicitudes, hasLength(7));

      final catalogoExterno = HttpParcelaRepository(
        client: client,
        sesionActual: () => admin,
        trabajadoresAsignablesUrl: Uri.https('ejemplo.test', '/listado'),
      );
      await catalogoExterno.listarAsignables(
        workerPublicId: admin.workerPublicId,
      );
      expect(solicitudes.last.headers['authorization'], isNull);
    },
  );

  test('guarda el directorio de chat por cuenta y rol desde el GET', () async {
    final dir = await Directory.systemTemp.createTemp('agrovida-contactos-');
    addTearDown(() => dir.delete(recursive: true));
    const cuenta = 'd64bfccd-d5d7-4fc1-96a9-0eac7d56370a';
    const contacto = '10d016a6-a6f5-4cad-97a1-fea690b635de';
    const worker = '41ec1496-2185-4eb4-a7e6-cefa43a449b1';
    final catalogo = ContactosChatLocal(directorio: () async => dir);
    final respuesta = <String, Object?>{
      'success': true,
      'worker': {
        'publicId': worker,
        'userPublicId': cuenta,
        'role': 'Administrador',
      },
      'empleados': [
        {'userPublicId': cuenta, 'fullName': 'Cuenta actual'},
        {
          'publicId': worker,
          'userPublicId': contacto,
          'fullName': 'Lucía Pérez',
        },
        {'publicId': worker, 'fullName': 'Cuenta sin UUID de login'},
      ],
      'parcelas': [],
    };
    final repository = HttpParcelaRepository(
      contactosChatLocal: catalogo,
      client: MockClient(
        (_) async => http.Response(jsonEncode(respuesta), 200),
      ),
    );
    Future<void> consultar() async {
      expect(
        (await repository.listar(workerPublicId: worker)).isSuccess,
        isTrue,
      );
    }

    await consultar();
    final copiaOffline = ContactosChatLocal(directorio: () async => dir);
    final contactos = await copiaOffline.leer(
      cuentaPublicId: cuenta,
      rol: 'Administrador',
    );
    expect(contactos!.single.publicId, contacto);
    expect(contactos.single.nombre, 'Lucía Pérez');
    expect(
      await copiaOffline.leer(cuentaPublicId: contacto, rol: 'Administrador'),
      isNull,
    );
    expect(
      await copiaOffline.leer(cuentaPublicId: cuenta, rol: 'Supervisor'),
      isNull,
    );

    (respuesta['worker'] as Map)['role'] = 'Supervisor';
    respuesta['contactosChat'] = respuesta['empleados'];
    await consultar();
    Future<int?> cantidadDelSupervisor() async => (await copiaOffline.leer(
      cuentaPublicId: cuenta,
      rol: 'Supervisor',
    ))?.length;
    expect(await cantidadDelSupervisor(), 1);

    respuesta.remove('contactosChat');
    respuesta['empleados'] = [];
    await consultar();
    expect(await cantidadDelSupervisor(), 1);

    respuesta['contactosChat'] = [];
    await consultar();
    expect(await cantidadDelSupervisor(), 0);
  });

  test(
    'lee el personal por parcela y resuelve los UUID con el directorio',
    () async {
      final repository = HttpParcelaRepository(
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'success': true,
              'worker': {'publicId': 'admin-1', 'role': 'Administrador'},
              'empleados': [
                {
                  'publicId': 'worker-2',
                  'fullName': 'Lucía Pérez',
                  'role': 'Trabajador',
                },
                {
                  'publicId': 'worker-3',
                  'fullName': 'María López',
                  'role': 'Supervisor',
                },
              ],
              'parcelas': [
                {
                  'publicId': 'norte',
                  'nombre': 'Norte',
                  'creador': {
                    'publicId': 'admin-1',
                    'nombre': 'Elena García',
                    'rol': 'Administrador',
                  },
                  'trabajadoresAsignados': [
                    {
                      'publicId': 'worker-1',
                      'nombre': 'Carlos Yoc',
                      'rol': 'Supervisor',
                    },
                    {
                      'publicId': 'worker-2',
                      'nombre': 'Lucía Pérez',
                      'rol': 'Trabajador',
                    },
                  ],
                },
                {
                  'publicId': 'sur',
                  'nombre': 'Sur',
                  'creadoPor': '35ecf44e-cdba-40e6-8f07-f5d9deb2ec9e',
                  'trabajadoresPublicIds': ['WORKER-3'],
                },
                {
                  'publicId': 'este',
                  'nombre': 'Este',
                  'creadoPor': 42,
                  'trabajadoresAsignados': [],
                },
                {'publicId': 'oeste', 'nombre': 'Oeste'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      final resultado = await repository.listar(workerPublicId: 'admin-1');
      expect(resultado.isSuccess, isTrue);
      final parcelas = {
        for (final parcela in resultado.parcelas)
          parcela.parcelaPublicId: parcela,
      };
      final norte = parcelas['norte']!.trabajadoresAsignados!;
      expect(norte.map((persona) => persona.nombre), [
        'Carlos Yoc',
        'Lucía Pérez',
      ]);
      expect(norte.map((persona) => persona.rol), ['Supervisor', 'Trabajador']);
      final sur = parcelas['sur']!.trabajadoresAsignados!.single;
      expect(sur.publicId, 'worker-3');
      expect(sur.nombre, 'María López');
      expect(parcelas['este']!.trabajadoresAsignados, isEmpty);
      expect(parcelas['este']!.creadoPorUsuarioPublicId, isNull);
      expect(parcelas['oeste']!.trabajadoresAsignados, isNull);

      final guardada = Terreno.fromMap(parcelas['norte']!.toMap());
      expect(guardada.creador?.publicId, 'admin-1');
      expect(guardada.creador?.nombre, 'Elena García');
      expect(guardada.creador?.rol, 'Administrador');
      final guardadaSur = Terreno.fromMap(parcelas['sur']!.toMap());
      expect(
        guardadaSur.creadoPorUsuarioPublicId,
        '35ecf44e-cdba-40e6-8f07-f5d9deb2ec9e',
      );
      expect(guardada.trabajadoresAsignados!.map((persona) => persona.nombre), [
        'Carlos Yoc',
        'Lucía Pérez',
      ]);
    },
  );

  test(
    'cada parcela conserva sus ciclos y distingue un catálogo faltante',
    () async {
      final repository = HttpParcelaRepository(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, endsWith('/MobileGetParcelas.php'));
          expect(
            request.url.queryParameters['trabajador_public_id'],
            'admin-uuid',
          );
          return http.Response(
            jsonEncode({
              'success': true,
              'worker': {'publicId': 'admin-uuid', 'role': 'Administrador'},
              'empleados': [],
              'parcelas': [
                {
                  'publicId': 'norte',
                  'nombre': 'Parcela Norte',
                  'ciclos': [
                    {
                      'publicId': 'ciclo-norte',
                      'nombre': 'Banano 2026',
                      'estado': 'Activo',
                    },
                  ],
                },
                {
                  'publicId': 'sur',
                  'nombre': 'Parcela Sur',
                  'ciclos': [
                    {
                      'publicId': 'ciclo-sur',
                      'nombre': 'Banano 2027',
                      'estado': 'Planificado',
                    },
                  ],
                },
                {
                  'publicId': 'sin-registros',
                  'nombre': 'Parcela 3',
                  'ciclos': [],
                },
                {'publicId': 'sin-catalogo', 'nombre': 'Parcela 4'},
              ],
            }),
            200,
          );
        }),
      );
      final catalogo = await repository.listarOpcionesActividad(
        workerPublicId: 'admin-uuid',
      );
      final parcelas = {
        for (final parcela in catalogo.parcelas) parcela.publicId: parcela,
      };
      expect(parcelas['norte']!.ciclos!.single.publicId, 'ciclo-norte');
      expect(parcelas['sur']!.ciclos!.single.publicId, 'ciclo-sur');
      expect(parcelas['sin-registros']!.ciclos, isEmpty);
      expect(parcelas['sin-catalogo']!.ciclos, isNull);

      final listado = await repository.listar(workerPublicId: 'admin-uuid');
      expect(listado.isSuccess, isTrue);
      final ciclosGuardados = {
        for (final parcela in listado.parcelas)
          parcela.parcelaPublicId: Terreno.fromMap(
            parcela.copyWith().toMap(),
          ).tieneCicloActivo,
      };
      expect(ciclosGuardados, {
        'norte': true,
        'sur': false,
        'sin-registros': false,
        'sin-catalogo': null,
      });
    },
  );

  test('consulta y convierte las parcelas del trabajador', () async {
    late http.Request sentRequest;
    final repository = HttpParcelaRepository(
      client: MockClient((request) async {
        sentRequest = request;
        return http.Response(
          jsonEncode({
            'success': true,
            'worker': {
              'publicId': 'worker-1',
              'username': 'andree@example.com',
            },
            'total': 1,
            'parcelas': [
              {
                'publicId': 'parcela-1',
                'codigo': 'PAR-000017',
                'nombre': 'Andree',
                'descripcion': 'Cultivo de banano',
                'areaHectareas': 7.98,
                'createdAt': '2026-10-18 16:55:36.71853',
                'trabajadorPublicId': 'otro-worker-no-confiable',
                'finca': {
                  'publicId': 'finca-1',
                  'nombre': 'Finca Andree',
                  'propietario': 'Andree',
                  'descripcion': 'Producción',
                },
                'puntos': [
                  {'orden': 2, 'latitud': 13.915974, 'longitud': -91.011679},
                  {'orden': 1, 'latitud': 13.917534, 'longitud': -91.011261},
                ],
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final result = await repository.listar(workerPublicId: 'WORKER-1');

    expect(result.isSuccess, isTrue);
    expect(result.parcelas, hasLength(1));
    expect(sentRequest.method, 'GET');
    expect(sentRequest.url.path, '/AgroVida/Mobile/MobileGetParcelas.php');
    expect(sentRequest.url.queryParameters['trabajador_public_id'], 'WORKER-1');
    final parcela = result.parcelas.single;
    expect(parcela.parcelaPublicId, 'parcela-1');
    expect(parcela.trabajadorPublicId, 'worker-1');
    expect(parcela.nombre, 'Andree');
    expect(parcela.propietario, 'Andree');
    expect(parcela.fincaNombre, 'Finca Andree');
    expect(parcela.limite, hasLength(2));
    expect(parcela.limite.first.latitud, 13.917534);
    expect(parcela.latitud, closeTo(13.916754, 0.000001));
    expect(parcela.creadoEn.year, 2026);
  });

  test('envía la creación de parcela con el contrato acordado', () async {
    late http.Request sentRequest;
    final repository = HttpParcelaRepository(
      client: MockClient((request) async {
        sentRequest = request;
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Parcela creada',
            'parcela': {
              'publicId': '79ba5977-e926-47be-aeda-c34c79226053',
              'trabajadoresAsignados': 2,
            },
          }),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final terreno = Terreno(
      fincaNombre: 'Finca El Paraíso',
      fincaDescripcion: 'Finca de producción de banano',
      nombre: 'Lote norte',
      descripcion: 'Sector norte',
      propietario: 'Juan Pérez',
      latitud: 14.63505,
      longitud: -90.50675,
      creadoEn: DateTime(2026, 9, 8),
      limite: const [
        PuntoBorde(latitud: 14.6352, longitud: -90.5072),
        PuntoBorde(latitud: 14.6356, longitud: -90.5068),
        PuntoBorde(latitud: 14.6350, longitud: -90.5063),
        PuntoBorde(latitud: 14.6344, longitud: -90.5067),
      ],
    );

    final result = await repository.crear(
      workerPublicId: '9b7952be-8a55-4ae1-a609-b3ee2f79e593',
      terreno: terreno,
      trabajadoresPublicIds: [' trabajador-1 ', 'supervisor-1', 'TRABAJADOR-1'],
    );

    expect(result.isSuccess, isTrue);
    expect(result.parcelaPublicId, '79ba5977-e926-47be-aeda-c34c79226053');
    expect(result.message, 'Parcela registrada y asignada a 2 personas.');
    expect(sentRequest.method, 'POST');
    expect(
      sentRequest.url.toString(),
      'https://breeding-brute-antirust.ngrok-free.dev/'
      'AgroVida/Mobile/MobileParcelas.php',
    );
    expect(sentRequest.headers['content-type'], contains('application/json'));
    expect(jsonDecode(sentRequest.body), {
      'accion': 'crear',
      'trabajador_public_id': '9b7952be-8a55-4ae1-a609-b3ee2f79e593',
      'finca': {
        'nombre': 'Finca El Paraíso',
        'propietario': 'Juan Pérez',
        'descripcion': 'Finca de producción de banano',
      },
      'parcela': {
        'nombre': 'Lote norte',
        'descripcion': 'Sector norte',
        'trabajadores_public_ids': ['trabajador-1', 'supervisor-1'],
        'puntos': [
          {'latitud': 14.6352, 'longitud': -90.5072},
          {'latitud': 14.6356, 'longitud': -90.5068},
          {'latitud': 14.6350, 'longitud': -90.5063},
          {'latitud': 14.6344, 'longitud': -90.5067},
        ],
      },
    });
  });

  test('no carga las parcelas si el GET reporta otra cuenta', () async {
    final repository = HttpParcelaRepository(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'worker': {'publicId': 'worker-otro'},
            'parcelas': [],
          }),
          200,
        ),
      ),
    );

    final result = await repository.listar(workerPublicId: 'worker-1');
    expect(result.isSuccess, isFalse);
    expect(result.message, contains('otra cuenta'));
    expect(result.parcelas, isEmpty);
  });

  for (final confirmadas in [null, 1]) {
    test(
      'mantiene la parcela creada con confirmación $confirmadas de 2 asignaciones',
      () async {
        var peticiones = 0;
        final repository = HttpParcelaRepository(
          client: MockClient((_) async {
            peticiones++;
            return http.Response(
              jsonEncode({
                'success': true,
                'parcela': {
                  'publicId': 'parcela-nueva',
                  'trabajadoresAsignados': ?confirmadas,
                },
              }),
              201,
            );
          }),
        );

        final resultado = await repository.crear(
          workerPublicId: 'administrador-1',
          terreno: Terreno(
            nombre: 'Lote norte',
            propietario: 'Juan Pérez',
            latitud: 14.6352,
            longitud: -90.5072,
            creadoEn: DateTime(2026, 9, 8),
          ),
          trabajadoresPublicIds: ['trabajador-1', 'supervisor-1'],
        );

        expect(resultado.isSuccess, isTrue);
        expect(resultado.parcelaPublicId, 'parcela-nueva');
        expect(
          resultado.message,
          confirmadas == null
              ? 'Parcela registrada. El servidor no confirmó las asignaciones.'
              : 'Parcela registrada. El servidor confirmó 1 de 2 asignaciones.',
        );
        expect(peticiones, 1);
      },
    );
  }

  test(
    'lee empleados sin correo desde el GET de parcelas del administrador',
    () async {
      final repository = HttpParcelaRepository(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/AgroVida/Mobile/MobileGetParcelas.php');
          expect(
            request.url.queryParameters['trabajador_public_id'],
            'administrador-1',
          );
          return http.Response(
            jsonEncode({
              'success': true,
              'worker': {
                'publicId': 'administrador-1',
                'role': 'Administrador',
              },
              'parcelas': [],
              'totalEmpleados': 3,
              'empleados': [
                {
                  'publicId': 'trabajador-1',
                  'userPublicId': 'login-1',
                  'username': 'cgomez',
                  'names': 'Carlos',
                  'lastNames': 'Gómez',
                  'role': 'Trabajador',
                },
                {
                  'publicId': 'supervisor-1',
                  'userPublicId': 'login-2',
                  'username': 'aperez',
                  'fullName': 'Ana Pérez',
                  'role': 'Supervisor',
                },
                {
                  'publicId': 'administrador-1',
                  'fullName': 'Andree',
                  'role': 'Administrador',
                },
              ],
            }),
            200,
          );
        }),
      );
      final cuentas = await repository.listarAsignables(
        workerPublicId: 'administrador-1',
      );
      expect(cuentas.map((cuenta) => cuenta.publicId), [
        'supervisor-1',
        'trabajador-1',
      ]);
      expect(cuentas.map((cuenta) => cuenta.rol), ['Supervisor', 'Trabajador']);
      expect(cuentas.map((cuenta) => cuenta.nombreVisible), [
        'Ana Pérez',
        'Carlos Gómez',
      ]);
      expect(cuentas.first.identificadorVisible, 'aperez');
      expect(cuentas.first.correo, isEmpty);
    },
  );

  test('no envía una parcela sin identificador del trabajador', () async {
    var requestCount = 0;
    final repository = HttpParcelaRepository(
      client: MockClient((_) async {
        requestCount++;
        return http.Response('{}', 200);
      }),
    );

    final result = await repository.crear(
      workerPublicId: '',
      terreno: Terreno(
        nombre: 'Lote norte',
        propietario: 'Juan Pérez',
        latitud: 14.6352,
        longitud: -90.5072,
        creadoEn: DateTime(2026, 9, 8),
      ),
    );

    expect(result.isSuccess, isFalse);
    expect(result.message, contains('iniciar sesión'));
    expect(requestCount, 0);
  });

  test('envía la edición de parcela con el contrato acordado', () async {
    late http.Request sentRequest;
    final repository = HttpParcelaRepository(
      client: MockClient((request) async {
        sentRequest = request;
        return http.Response(
          jsonEncode({'success': true, 'message': 'Parcela actualizada'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final terreno = Terreno(
      id: 8,
      parcelaPublicId: '79ba5977-e926-47be-aeda-c34c79226053',
      nombre: 'Lote norte ampliado',
      descripcion: 'Se modificaron los límites',
      propietario: 'Juan Pérez',
      latitud: 14.6351,
      longitud: -90.5067,
      creadoEn: DateTime(2026, 9, 8),
      limite: const [
        PuntoBorde(latitud: 14.6352, longitud: -90.5072),
        PuntoBorde(latitud: 14.6358, longitud: -90.5067),
        PuntoBorde(latitud: 14.6351, longitud: -90.5061),
        PuntoBorde(latitud: 14.6343, longitud: -90.5068),
      ],
    );

    final result = await repository.editar(
      workerPublicId: '9b7952be-8a55-4ae1-a609-b3ee2f79e593',
      parcelaPublicId: terreno.parcelaPublicId,
      terreno: terreno,
    );

    expect(result.isSuccess, isTrue);
    expect(sentRequest.method, 'POST');
    expect(
      sentRequest.url.toString(),
      'https://breeding-brute-antirust.ngrok-free.dev/'
      'AgroVida/Mobile/MobileParcelas.php',
    );
    expect(sentRequest.headers['content-type'], contains('application/json'));
    expect(jsonDecode(sentRequest.body), {
      'accion': 'editar',
      'trabajador_public_id': '9b7952be-8a55-4ae1-a609-b3ee2f79e593',
      'parcela_public_id': '79ba5977-e926-47be-aeda-c34c79226053',
      'parcela': {
        'nombre': 'Lote norte ampliado',
        'descripcion': 'Se modificaron los límites',
        'puntos': [
          {'latitud': 14.6352, 'longitud': -90.5072},
          {'latitud': 14.6358, 'longitud': -90.5067},
          {'latitud': 14.6351, 'longitud': -90.5061},
          {'latitud': 14.6343, 'longitud': -90.5068},
        ],
      },
    });
  });

  test('no edita una parcela sin identificador del servidor', () async {
    var requestCount = 0;
    final repository = HttpParcelaRepository(
      client: MockClient((_) async {
        requestCount++;
        return http.Response('{}', 200);
      }),
    );

    final result = await repository.editar(
      workerPublicId: '9b7952be-8a55-4ae1-a609-b3ee2f79e593',
      parcelaPublicId: '',
      terreno: Terreno(
        nombre: 'Lote norte',
        propietario: 'Juan Pérez',
        latitud: 14.6352,
        longitud: -90.5072,
        creadoEn: DateTime(2026, 9, 8),
      ),
    );

    expect(result.isSuccess, isFalse);
    expect(result.message, contains('identificador del servidor'));
    expect(requestCount, 0);
  });

  test('envía la eliminación de parcela con el contrato acordado', () async {
    late http.Request sentRequest;
    final repository = HttpParcelaRepository(
      client: MockClient((request) async {
        sentRequest = request;
        return http.Response(
          jsonEncode({'success': true, 'message': 'Parcela eliminada'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final result = await repository.eliminar(
      workerPublicId: '9b7952be-8a55-4ae1-a609-b3ee2f79e593',
      parcelaPublicId: '79ba5977-e926-47be-aeda-c34c79226053',
    );

    expect(result.isSuccess, isTrue);
    expect(sentRequest.method, 'POST');
    expect(
      sentRequest.url.toString(),
      'https://breeding-brute-antirust.ngrok-free.dev/'
      'AgroVida/Mobile/MobileParcelas.php',
    );
    expect(sentRequest.headers['content-type'], contains('application/json'));
    expect(jsonDecode(sentRequest.body), {
      'accion': 'eliminar',
      'trabajador_public_id': '9b7952be-8a55-4ae1-a609-b3ee2f79e593',
      'parcela_public_id': '79ba5977-e926-47be-aeda-c34c79226053',
    });
  });

  test('no elimina una parcela sin identificador del servidor', () async {
    var requestCount = 0;
    final repository = HttpParcelaRepository(
      client: MockClient((_) async {
        requestCount++;
        return http.Response('{}', 200);
      }),
    );

    final result = await repository.eliminar(
      workerPublicId: '9b7952be-8a55-4ae1-a609-b3ee2f79e593',
      parcelaPublicId: '',
    );

    expect(result.isSuccess, isFalse);
    expect(result.message, contains('identificador del servidor'));
    expect(requestCount, 0);
  });
}
