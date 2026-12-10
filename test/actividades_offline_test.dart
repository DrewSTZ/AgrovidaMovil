import 'dart:convert';
import 'dart:io';

import 'package:agrovida_movil/data/actividad_repository.dart';
import 'package:agrovida_movil/data/actividades_local.dart';
import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/models/actividad.dart';
import 'package:agrovida_movil/models/actividad_remota.dart';
import 'package:agrovida_movil/state/actividades_offline.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _trabajador = AuthenticatedUser(
  publicId: 'cuenta-de-lucia',
  workerPublicId: 'trabajador-de-lucia',
  username: 'lucia',
  names: 'Lucía',
  lastNames: '',
  email: '',
  role: 'Trabajador',
);

void main() {
  test(
    'restaura cambios sin internet y verifica el servidor antes de reintentar',
    () async {
      final directorio = await Directory.systemTemp.createTemp(
        'agrovida_actividades_',
      );
      addTearDown(() => directorio.delete(recursive: true));
      var estadoServidor = 'ASIGNADA';
      var conInternet = true;
      final envios = <String>[];
      final cliente = MockClient((request) async {
        if (!conInternet) throw http.ClientException('Sin conexión');
        if (request.method == 'GET') return _listado(estadoServidor);
        final datos = jsonDecode(request.body) as Map;
        expect(datos['trabajador_public_id'], _trabajador.workerPublicId);
        expect(datos['actividad_public_id'], 'riego-1');
        final accion = datos['accion'] as String;
        envios.add(accion);
        if (accion == 'iniciar') {
          expect(estadoServidor, 'ASIGNADA');
          estadoServidor = 'EN_PROCESO';
          throw http.ClientException('Se perdió la respuesta del servidor');
        }
        expect(accion, 'completar');
        expect(estadoServidor, 'EN_PROCESO');
        estadoServidor = 'COMPLETADA';
        return _json({'success': true, 'estado': estadoServidor});
      });
      addTearDown(cliente.close);
      final remoto = HttpActividadApiRepository(client: cliente);
      ActividadesOffline abrir() => ActividadesOffline(
        usuario: _trabajador,
        remoto: remoto,
        local: _local(directorio),
      );

      final inicial = abrir();
      await inicial.sincronizar();
      expect(
        (await inicial.listar(
          workerPublicId: _trabajador.workerPublicId,
        )).single.publicId,
        'riego-1',
      );
      conInternet = false;
      await _cambiar(inicial, ActividadAccion.iniciar);
      expect(inicial.actividad('riego-1')?.estado, EstadoActividad.enProceso);
      await _cambiar(inicial, ActividadAccion.completar);
      await inicial.sincronizar();
      expect(inicial.actividad('riego-1')?.estado, EstadoActividad.completada);
      expect(envios, isEmpty);
      inicial.dispose();

      final restaurado = abrir();
      addTearDown(restaurado.dispose);
      final lista = await restaurado.listar(
        workerPublicId: _trabajador.workerPublicId,
      );
      expect(lista.single.estado, EstadoActividad.completada);
      expect(restaurado.cantidadPendientes, 2);
      final otraCuenta = ActividadesLocal(
        usuarioPublicId: 'cuenta-otra',
        trabajadorPublicId: 'trabajador-otro',
        directorio: () async => directorio,
      );
      expect((await otraCuenta.leer()).actividades, isEmpty);
      expect((await otraCuenta.leer()).pendientes, isEmpty);

      conInternet = true;
      restaurado.activar(true);
      await restaurado.sincronizar();
      expect(envios, ['iniciar']);
      expect(restaurado.cantidadPendientes, 2);
      await restaurado.sincronizar();
      expect(envios, ['iniciar', 'completar']);
      expect(restaurado.cantidadPendientes, 0);
      expect(
        restaurado.actividad('riego-1')?.estado,
        EstadoActividad.completada,
      );
      expect((await _local(directorio).leer()).pendientes, isEmpty);
    },
  );

  test(
    'conserva el rechazo y permite reintentarlo desde la pantalla',
    () async {
      final directorio = await Directory.systemTemp.createTemp(
        'agrovida_actividades_rechazo_',
      );
      addTearDown(() => directorio.delete(recursive: true));
      var intentos = 0;
      var estadoServidor = 'EN_PROCESO';
      final cliente = MockClient((request) async {
        if (request.method == 'GET') return _listado(estadoServidor);
        if (++intentos == 1) {
          return _json({
            'success': false,
            'message': 'El cambio fue rechazado.',
          }, estado: 403);
        }
        estadoServidor = 'COMPLETADA';
        return _json({'success': true, 'estado': estadoServidor});
      });
      addTearDown(cliente.close);
      final control = ActividadesOffline(
        usuario: _trabajador,
        remoto: HttpActividadApiRepository(client: cliente),
        local: _local(directorio),
      );
      addTearDown(control.dispose);

      await control.sincronizar();
      await _cambiar(control, ActividadAccion.completar);
      await control.sincronizar();
      expect(control.error('riego-1'), 'El cambio fue rechazado.');
      expect(control.actividad('riego-1')?.estado, EstadoActividad.enProceso);
      expect(control.cantidadPendientes, 1);
      expect(
        (await _local(directorio).leer()).pendientes.single.error,
        'El cambio fue rechazado.',
      );

      await control.sincronizar();
      expect(intentos, 1);
      await control.sincronizar(reintentarRechazados: true);
      expect(intentos, 2);
      expect(control.cantidadPendientes, 0);
      expect(control.actividad('riego-1')?.estado, EstadoActividad.completada);
    },
  );
}

Future<void> _cambiar(
  ActividadesOffline control,
  ActividadAccion accion,
) async {
  final resultado = await control.cambiarEstado(
    workerPublicId: _trabajador.workerPublicId,
    actividadPublicId: 'riego-1',
    accion: accion,
  );
  expect(resultado.isSuccess, isTrue);
}

ActividadesLocal _local(Directory directorio) => ActividadesLocal(
  usuarioPublicId: _trabajador.publicId,
  trabajadorPublicId: _trabajador.workerPublicId,
  directorio: () async => directorio,
);

http.Response _listado(String estado) => _json({
  'success': true,
  'actividades': [
    {
      'publicId': 'riego-1',
      'titulo': 'Riego del lote norte',
      'parcelaNombre': 'Lote norte',
      'responsablePublicId': _trabajador.workerPublicId,
      'estado': estado,
    },
    {
      'publicId': 'actividad-ajena',
      'titulo': 'Inspección',
      'responsablePublicId': 'otra-persona',
      'estado': 'ASIGNADA',
    },
  ],
});

http.Response _json(Map<String, Object?> datos, {int estado = 200}) =>
    http.Response(
      jsonEncode(datos),
      estado,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
