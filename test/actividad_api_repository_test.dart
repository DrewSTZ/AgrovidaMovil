import 'dart:convert';

import 'package:agrovida_movil/data/actividad_repository.dart';
import 'package:agrovida_movil/models/actividad.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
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
              'actividad': {'public_id': 'actividad-uuid'},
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
        'tipo': 'RIEGO',
        'titulo': 'Riego de parcela norte',
        'descripcion': 'Aplicar riego durante 30 minutos',
        'prioridad': 'ALTA',
        'fecha_programada': '2026-09-27T08:00:00',
      },
    });
  });

  test('no envía actividades sin trabajador, parcela o responsable', () async {
    var requestCount = 0;
    final repository = HttpActividadApiRepository(
      client: MockClient((_) async {
        requestCount++;
        return http.Response('{}', 200);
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
    expect(
      (await repository.crear(
        workerPublicId: 'trabajador-uuid',
        actividad: activity(responsablePublicId: ''),
      )).isSuccess,
      isFalse,
    );
    expect(requestCount, 0);
  });
}
