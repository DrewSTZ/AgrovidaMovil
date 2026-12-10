import 'dart:convert';

import 'package:agrovida_movil/data/actividad_repository.dart';
import 'package:agrovida_movil/data/actividades_local.dart';
import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/models/actividad_remota.dart';
import 'package:agrovida_movil/screens/actividades_page.dart';
import 'package:agrovida_movil/state/actividades_offline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'muestra el estado pendiente al iniciar y completar sin internet',
    (tester) async {
      const usuario = AuthenticatedUser(
        workerPublicId: 'usuario-actual',
        username: 'usuario',
        email: '',
        names: 'Usuario',
        lastNames: '',
        role: 'Trabajador',
      );
      final local = _ActividadesEnMemoria(
        ActividadesGuardadas(
          descargadas: true,
          actividades: [
            ActividadRemota.fromJson({
              'publicId': 'asignacion-propia',
              'titulo': 'Riego asignado',
              'responsablePublicId': 'usuario-actual',
              'estado': 'ASIGNADA',
            }),
          ],
        ),
      );
      final cliente = MockClient(
        (request) async => throw http.ClientException('Sin red'),
      );
      final control = ActividadesOffline(
        usuario: usuario,
        remoto: HttpActividadApiRepository(client: cliente),
        local: local,
      );
      addTearDown(cliente.close);
      addTearDown(control.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: ActividadesPage(usuario: usuario, repository: control),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Riego asignado'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar'));
      await tester.pumpAndSettle();
      expect(find.text('En proceso'), findsOneWidget);
      expect(find.text('Pendiente de sincronizar'), findsOneWidget);

      await tester.tap(find.text('Riego asignado'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Completar'));
      await tester.pumpAndSettle();
      expect(find.text('Completada'), findsOneWidget);
      expect(find.text('2 cambios pendientes de sincronizar'), findsOneWidget);
      expect(local.datos.pendientes.map((cambio) => cambio.accion), [
        ActividadAccion.iniciar,
        ActividadAccion.completar,
      ]);
    },
  );

  for (final rol in ['Trabajador', 'Supervisor']) {
    testWidgets('$rol solo ve su asignación y puede iniciarla y completarla', (
      tester,
    ) async {
      var estado = 'ASIGNADA';
      final acciones = <String>[];
      final repository = HttpActividadApiRepository(
        client: MockClient((request) async {
          if (request.method == 'GET') return _listado(estado);
          final data = jsonDecode(request.body) as Map<String, dynamic>;
          expect(data['actividad_public_id'], 'asignacion-propia');
          expect(data['trabajador_public_id'], 'usuario-actual');
          acciones.add(data['accion'] as String);
          estado = data['accion'] == 'iniciar' ? 'EN_PROCESO' : 'COMPLETADA';
          return http.Response(
            jsonEncode({'success': true, 'estado': estado}),
            200,
          );
        }),
      );
      await _abrirActividades(tester, rol, repository);
      expect(find.text('Riego asignado'), findsOneWidget);
      expect(find.text('Actividad ajena'), findsNothing);
      expect(find.text('Actividad sin responsable'), findsNothing);
      expect(find.text('Nueva actividad'), findsNothing);
      await tester.tap(find.text('Riego asignado'));
      await tester.pumpAndSettle();
      expect(find.text('Completar'), findsNothing);
      expect(find.text('Cancelar actividad'), findsNothing);
      expect(find.text('Observaciones'), findsNothing);
      expect(find.text('Nota devuelta por el servidor'), findsNothing);
      await tester.tap(find.text('Iniciar'));
      await tester.pumpAndSettle();
      expect(find.text('En proceso'), findsOneWidget);
      await tester.tap(find.text('Riego asignado'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Completar'));
      await tester.pumpAndSettle();
      expect(find.text('Completada'), findsOneWidget);
      expect(acciones, ['iniciar', 'completar']);
    });
  }

  testWidgets('conserva la asignación cuando el servidor no admite iniciar', (
    tester,
  ) async {
    final repository = HttpActividadApiRepository(
      client: MockClient((request) async {
        if (request.method == 'GET') return _listado('ASIGNADA');
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'La acción solicitada no es válida.',
          }),
          400,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    await _abrirActividades(tester, 'Trabajador', repository);
    await tester.tap(find.text('Riego asignado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar'));
    await tester.pumpAndSettle();

    expect(find.text('Asignada'), findsOneWidget);
    expect(find.text('Completar'), findsNothing);
    expect(
      find.text('El servidor aún no permite iniciar actividades desde la app.'),
      findsOneWidget,
    );
  });

  testWidgets('el administrador solo puede cancelar una actividad en proceso', (
    tester,
  ) async {
    var estado = 'ASIGNADA';
    var intentos = 0;
    final repository = HttpActividadApiRepository(
      client: MockClient((request) async {
        if (request.method == 'GET') return _listado(estado);
        final data = jsonDecode(request.body) as Map<String, dynamic>;
        expect(data['accion'], 'cancelar');
        expect(data['actividad_public_id'], 'asignacion-propia');
        if (++intentos == 1) {
          return http.Response(
            '{"success":false,"message":"Acción rechazada"}',
            403,
          );
        }
        estado = 'CANCELADA';
        return http.Response('{"success":true,"estado":"CANCELADA"}', 200);
      }),
    );
    await _abrirActividades(tester, 'Administrador', repository);
    expect(find.text('Riego asignado'), findsOneWidget);
    expect(find.text('Actividad ajena'), findsOneWidget);
    expect(find.text('Nueva actividad'), findsOneWidget);
    await tester.tap(find.text('Riego asignado'));
    await tester.pumpAndSettle();
    expect(find.text('Iniciar'), findsNothing);
    expect(find.text('Asignada'), findsOneWidget);
    expect(find.text('Cancelar actividad'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    estado = 'EN_PROCESO';
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Riego asignado'));
    await tester.pumpAndSettle();
    expect(find.text('Cancelar actividad'), findsOneWidget);

    Future<void> cancelar() async {
      await tester.tap(find.text('Cancelar actividad'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar cancelación'));
      await tester.pumpAndSettle();
    }

    await cancelar();
    expect(find.text('Acción rechazada'), findsOneWidget);
    expect(find.text('En proceso'), findsOneWidget);
    await cancelar();
    expect(find.text('Cancelada'), findsOneWidget);
    expect(intentos, 2);
    await tester.tap(find.text('Riego asignado'));
    await tester.pumpAndSettle();
    expect(find.text('Cancelar actividad'), findsNothing);
  });
}

Future<void> _abrirActividades(
  WidgetTester tester,
  String rol,
  ActividadApiRepository repository,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ActividadesPage(
        usuario: AuthenticatedUser(
          workerPublicId: 'usuario-actual',
          username: 'usuario',
          email: '',
          names: 'Usuario',
          lastNames: '',
          role: rol,
        ),
        repository: repository,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

http.Response _listado(String estado) => http.Response(
  jsonEncode({
    'success': true,
    'actividades': [
      {
        'publicId': 'asignacion-propia',
        'titulo': 'Riego asignado',
        'parcelaNombre': 'Lote norte',
        'responsablePublicId': 'usuario-actual',
        'estado': estado,
        'observaciones': 'Nota devuelta por el servidor',
      },
      {
        'publicId': 'asignacion-ajena',
        'titulo': 'Actividad ajena',
        'parcelaNombre': 'Lote sur',
        'responsablePublicId': 'otro-usuario',
        'trabajadorPublicId': 'usuario-actual',
        'estado': 'ASIGNADA',
      },
      {
        'publicId': 'sin-asignacion-confirmada',
        'titulo': 'Actividad sin responsable',
        'parcelaNombre': 'Lote sur',
        'trabajadorPublicId': 'usuario-actual',
        'estado': 'ASIGNADA',
      },
    ],
  }),
  200,
);

class _ActividadesEnMemoria extends ActividadesLocal {
  _ActividadesEnMemoria(this.datos)
    : super(usuarioPublicId: 'cuenta', trabajadorPublicId: 'usuario-actual');

  ActividadesGuardadas datos;

  @override
  Future<ActividadesGuardadas> leer() async => datos;

  @override
  Future<void> guardar(ActividadesGuardadas nuevos) async {
    datos = nuevos;
  }
}
