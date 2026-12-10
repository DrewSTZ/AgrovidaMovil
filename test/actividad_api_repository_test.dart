import 'dart:convert';

import 'package:agrovida_movil/data/actividad_repository.dart';
import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/models/actividad.dart';
import 'package:agrovida_movil/models/actividad_remota.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'envía el Bearer en el GET y el POST y permite reintentar si vence',
    () async {
      const usuario = AuthenticatedUser(
        workerPublicId: 'trabajador-uuid',
        accessToken: 'token-actividades',
        username: 'usuario',
        email: '',
        names: 'Ana',
        lastNames: '',
        role: 'Trabajador',
      );
      AuthenticatedUser? sesion = usuario;
      final solicitudes = <http.Request>[];
      var tokenVencido = true;
      final repository = HttpActividadApiRepository(
        sesionActual: () => sesion,
        client: MockClient((request) async {
          solicitudes.add(request);
          expect(
            request.headers['Authorization'],
            'Bearer ${sesion!.accessToken}',
          );
          if (request.method == 'GET') {
            return http.Response('{"success":true,"actividades":[]}', 200);
          }
          return tokenVencido
              ? http.Response(
                  '{"success":false,"message":"Token vencido"}',
                  401,
                )
              : http.Response('{"success":true,"estado":"EN_PROCESO"}', 200);
        }),
      );
      expect(
        await repository.listar(workerPublicId: ' TRABAJADOR-UUID '),
        isEmpty,
      );
      final vencida = await repository.cambiarEstado(
        workerPublicId: usuario.workerPublicId,
        actividadPublicId: 'actividad-1',
        accion: ActividadAccion.iniciar,
      );
      expect(vencida.isSuccess, isFalse);
      expect(vencida.reintentable, isTrue);
      expect(vencida.message, contains('iniciar sesión'));
      final tokenRenovado = List.filled(64, 'a').join();
      sesion = AuthenticatedUser.fromStoredData({
        ...usuario.toStoredData(),
        'accessToken': tokenRenovado,
      });
      tokenVencido = false;
      final reintento = await repository.cambiarEstado(
        workerPublicId: usuario.workerPublicId,
        actividadPublicId: 'actividad-1',
        accion: ActividadAccion.iniciar,
      );
      expect(reintento.isSuccess, isTrue);
      expect(
        solicitudes.last.headers['Authorization'],
        'Bearer $tokenRenovado',
      );
      sesion = null;
      final anterior = await repository.cambiarEstado(
        workerPublicId: usuario.workerPublicId,
        actividadPublicId: 'actividad-1',
        accion: ActividadAccion.iniciar,
      );
      expect(anterior.isSuccess, isFalse);
      expect(anterior.reintentable, isTrue);
      expect(solicitudes.map((request) => request.method), [
        'GET',
        'POST',
        'POST',
      ]);
    },
  );

  test('consulta y lee las actividades por UUID del trabajador', () async {
    final repository = HttpActividadApiRepository(
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, endsWith('/MobileGetActivities.php'));
        expect(request.url.queryParameters, {
          'trabajador_public_id': 'trabajador-uuid',
        });
        return http.Response(
          '{"success":true,"worker":{"publicId":"trabajador-uuid"},'
          '"actividades":[{"public_id":"actividad-uuid","titulo":"Riego",'
          '"parcela":{"publicId":"parcela-uuid","nombre":"Lote norte"},'
          '"responsable_public_id":"trabajador-uuid","prioridad":"CRITICA",'
          '"fecha_programada":"2026-12-04 10:30:00","estado":"ASIGNADA"}]}',
          200,
        );
      }),
    );
    final actividad = (await repository.listar(
      workerPublicId: 'trabajador-uuid',
    )).single;
    expect(actividad.parcelaNombre, 'Lote norte');
    expect(actividad.parcelaPublicId, 'parcela-uuid');
    expect(actividad.asignadaA('trabajador-uuid'), isTrue);
    expect(actividad.prioridad, PrioridadActividad.critica);
    expect(actividad.fechaProgramada, DateTime(2026, 12, 4, 10, 30));
    expect(actividad.estado, EstadoActividad.asignada);
  });

  test(
    'envía el POST de transición y exige confirmación del servidor',
    () async {
      final repository = HttpActividadApiRepository(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, endsWith('/MobileActivities.php'));
          expect(jsonDecode(request.body), {
            'accion': 'iniciar',
            'trabajador_public_id': 'trabajador-uuid',
            'actividad_public_id': 'actividad-uuid',
          });
          return http.Response('{"success":true,"estado":"EN_PROCESO"}', 200);
        }),
      );
      final resultado = await repository.cambiarEstado(
        workerPublicId: 'trabajador-uuid',
        actividadPublicId: 'actividad-uuid',
        accion: ActividadAccion.iniciar,
      );
      expect(resultado.isSuccess, isTrue);
      expect(resultado.estado, EstadoActividad.enProceso);
    },
  );

  test('envía la actividad con el contrato acordado', () async {
    late http.Request sentRequest;
    final repository = HttpActividadApiRepository(
      client: MockClient((request) async {
        sentRequest = request;
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Actividad creada',
            'data': {
              'actividad': {
                'public_id': 'actividad-uuid',
                'estado': 'ASIGNADA',
              },
            },
          }),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final actividad = Actividad(
      terrenoId: 7,
      parcelaPublicId: 'parcela-uuid',
      responsablePublicId: 'responsable-uuid',
      cicloPublicId: 'ciclo-uuid',
      tipo: 'RIEGO',
      titulo: 'Riego de parcela norte',
      descripcion: 'Aplicar riego durante 30 minutos',
      prioridad: PrioridadActividad.alta,
      estado: EstadoActividad.pendiente,
      fecha: DateTime(2026, 9, 27, 8),
      creadoEn: DateTime(2026, 9, 26),
    );

    final result = await repository.crear(
      workerPublicId: 'trabajador-uuid',
      actividad: actividad,
    );

    expect(result.isSuccess, isTrue);
    expect(result.actividadPublicId, 'actividad-uuid');
    expect(result.estado, EstadoActividad.asignada);
    expect(sentRequest.method, 'POST');
    expect(
      sentRequest.url.toString(),
      'https://breeding-brute-antirust.ngrok-free.dev/'
      'AgroVida/Mobile/MobileActivities.php',
    );
    expect(sentRequest.headers['content-type'], contains('application/json'));
    expect(jsonDecode(sentRequest.body), {
      'accion': 'crear',
      'trabajador_public_id': 'trabajador-uuid',
      'actividad': {
        'parcela_public_id': 'parcela-uuid',
        'responsable_public_id': 'responsable-uuid',
        'ciclo_public_id': 'ciclo-uuid',
        'tipo': 'RIEGO',
        'titulo': 'Riego de parcela norte',
        'descripcion': 'Aplicar riego durante 30 minutos',
        'prioridad': 'ALTA',
        'fecha_programada': '2026-09-27T08:00:00',
      },
    });
  });

  test('exige trabajador y parcela, pero el responsable es opcional', () async {
    var requestCount = 0;
    late http.Request sentRequest;
    final repository = HttpActividadApiRepository(
      client: MockClient((request) async {
        requestCount++;
        sentRequest = request;
        return http.Response(
          '{"success":true,"actividad":{"public_id":"pendiente-uuid","estado":"PENDIENTE"}}',
          201,
        );
      }),
    );
    Actividad activity({
      String parcelaPublicId = 'parcela-uuid',
      String responsablePublicId = 'responsable-uuid',
    }) {
      return Actividad(
        terrenoId: 7,
        parcelaPublicId: parcelaPublicId,
        responsablePublicId: responsablePublicId,
        tipo: 'RIEGO',
        titulo: 'Riego',
        descripcion: 'Regar',
        estado: EstadoActividad.pendiente,
        fecha: DateTime(2026, 9, 27, 8),
        creadoEn: DateTime(2026, 9, 26),
      );
    }

    expect(
      (await repository.crear(
        workerPublicId: '',
        actividad: activity(),
      )).isSuccess,
      isFalse,
    );
    expect(
      (await repository.crear(
        workerPublicId: 'trabajador-uuid',
        actividad: activity(parcelaPublicId: ''),
      )).isSuccess,
      isFalse,
    );
    expect(requestCount, 0);
    final result = await repository.crear(
      workerPublicId: 'supervisor-uuid',
      actividad: activity(responsablePublicId: ''),
    );
    expect(result.isSuccess, isTrue);
    expect(result.estado, EstadoActividad.pendiente);
    expect(result.actividadPublicId, 'pendiente-uuid');
    expect(requestCount, 1);
    final sentActivity =
        (jsonDecode(sentRequest.body) as Map)['actividad'] as Map;
    expect(sentActivity.containsKey('responsable_public_id'), isFalse);
  });
}
