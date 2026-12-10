import 'dart:convert';
import 'dart:io';

import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/data/diagnostico_repository.dart';
import 'package:agrovida_movil/data/diagnosticos_local.dart';
import 'package:agrovida_movil/models/banana_diagnosis.dart';
import 'package:agrovida_movil/models/banana_leaf_validation.dart';
import 'package:agrovida_movil/screens/diagnostico_page.dart';
import 'package:agrovida_movil/state/diagnosticos_offline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const _usuario = AuthenticatedUser(
  publicId: 'cuenta-de-campo',
  workerPublicId: 'trabajador-de-campo',
  username: 'campo',
  email: '',
  names: 'Lucía',
  lastNames: '',
  role: 'Trabajador',
);

void main() {
  testWidgets('abre la foto y el resultado guardados sin internet', (
    tester,
  ) async {
    final local = _DiagnosticosEnMemoria(
      DiagnosticoGuardado(
        upload: _diagnostico(
          File('assets/branding/agrovida_logo.png').absolute.path,
          id: '0e23aaa5-b4c7-4ccc-baaf-b765d64cb2ae',
        ),
      ),
    );
    final control = DiagnosticosOffline(
      usuario: _usuario,
      remoto: HttpDiagnosticoApiRepository(client: _Servidor()),
      local: local,
    );
    addTearDown(control.dispose);
    await tester.runAsync(control.sincronizar);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiagnosticoPage(
            authenticatedUser: _usuario,
            apiRepository: control,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Diagnósticos guardados (1 pendiente)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pendiente de sincronizar'), findsOneWidget);
    await tester.tap(find.text('Resultado no concluyente'));
    await tester.pumpAndSettle();
    expect(find.text('Lote norte'), findsOneWidget);
    expect(find.text('Ver completa'), findsOneWidget);
  });

  test(
    'copia la foto y recupera el diagnóstico antes de sincronizar otra vez',
    () async {
      final temporal = await Directory.systemTemp.createTemp(
        'agrovida_diagnosticos_offline_',
      );
      addTearDown(() => temporal.delete(recursive: true));
      final foto = await File(
        '${temporal.path}/captura.jpg',
      ).writeAsBytes([255, 216, 255, 217]);
      final cliente = _Servidor();
      final remoto = HttpDiagnosticoApiRepository(client: cliente);
      final local = _local(temporal);
      final inicial = DiagnosticosOffline(
        usuario: _usuario,
        remoto: remoto,
        local: local,
      );
      final solicitud = _diagnostico(foto.path);

      final resultado = await inicial.crear(solicitud);
      expect(resultado.isSuccess, isTrue);
      expect(resultado.registroLocalId, isNotNull);
      await inicial.sincronizar();
      final guardado = inicial.guardados.single;
      expect(guardado.estado, EstadoDiagnosticoLocal.pendiente);
      expect(guardado.upload.imagePath, isNot(foto.path));
      final id = guardado.id;
      inicial.dispose();
      await foto.delete();

      final reabierto = DiagnosticosOffline(
        usuario: _usuario,
        remoto: remoto,
        local: _local(temporal),
      );
      addTearDown(reabierto.dispose);
      await reabierto.sincronizar();
      final recuperado = reabierto.guardados.single;
      expect(recuperado.id, id);
      expect(await File(recuperado.upload.imagePath).readAsBytes(), [
        255,
        216,
        255,
        217,
      ]);
      expect(
        recuperado.upload.diagnosis.probabilities,
        solicitud.diagnosis.probabilities,
      );
      expect(recuperado.upload.capturedAt, solicitud.capturedAt);
      final otraCuenta = DiagnosticosLocal(
        usuarioPublicId: 'otra-cuenta',
        trabajadorPublicId: _usuario.workerPublicId,
        directorio: () async => temporal,
      );
      expect(await otraCuenta.leer(), isEmpty);

      cliente.enLinea = true;
      await reabierto.sincronizar();
      expect(cliente.ids, [id]);
      expect(reabierto.cantidadPendientes, 0);
      expect(
        (await local.leer()).single.estado,
        EstadoDiagnosticoLocal.sincronizado,
      );
      expect(
        (await local.leer()).single.diagnosticoPublicId,
        'diagnostico-servidor',
      );
      expect(await File(recuperado.upload.imagePath).exists(), isTrue);
    },
  );

  test(
    'conserva el diagnóstico si el servidor no confirma un envío iniciado',
    () async {
      final temporal = await Directory.systemTemp.createTemp(
        'agrovida_diagnosticos_confirmacion_',
      );
      addTearDown(() => temporal.delete(recursive: true));
      final foto = await File(
        '${temporal.path}/captura.jpg',
      ).writeAsBytes([255, 216, 255, 217]);
      final cliente = _Servidor()
        ..enLinea = true
        ..perderRespuesta = true;
      final remoto = HttpDiagnosticoApiRepository(client: cliente);
      final local = _local(temporal);
      final control = DiagnosticosOffline(
        usuario: _usuario,
        remoto: remoto,
        local: local,
      );
      addTearDown(control.dispose);

      final resultado = await control.crear(_diagnostico(foto.path));
      await control.sincronizar();
      final guardado = control.guardados.single;
      expect(guardado.id, resultado.registroLocalId);
      expect(guardado.estado, EstadoDiagnosticoLocal.porConfirmar);
      expect(
        (await local.leer()).single.estado,
        EstadoDiagnosticoLocal.porConfirmar,
      );
      await control.sincronizar();
      expect(cliente.ids, [guardado.id]);

      cliente.perderRespuesta = false;
      await control.reintentar(guardado.id);
      expect(cliente.ids, [guardado.id, guardado.id]);
      expect(
        control.guardados.single.estado,
        EstadoDiagnosticoLocal.sincronizado,
      );
    },
  );
}

DiagnosticosLocal _local(Directory directorio) => DiagnosticosLocal(
  usuarioPublicId: _usuario.publicId,
  trabajadorPublicId: _usuario.workerPublicId,
  directorio: () async => directorio,
);

DiagnosticoUpload _diagnostico(String foto, {String id = ''}) =>
    DiagnosticoUpload(
      clientPublicId: id,
      workerPublicId: _usuario.workerPublicId,
      parcelaPublicId: 'parcela-norte',
      parcelaNombre: 'Lote norte',
      imagePath: foto,
      imageName: 'captura.jpg',
      origin: 'CAMARA',
      capturedAt: DateTime.utc(2026, 12, 8, 17, 25),
      diagnosis: const BananaDiagnosisResult(
        label: BananaDiagnosisLabel.noConcluyente,
        predictedLabel: BananaDiagnosisLabel.sigatoka,
        confidence: 0.84,
        probabilities: {
          BananaDiagnosisLabel.sigatoka: 0.84,
          BananaDiagnosisLabel.cordana: 0.16,
        },
        modelVersion: 'agrovida-banano-v2',
        elapsed: Duration(milliseconds: 250),
      ),
      leafValidation: const BananaLeafValidationResult(
        isBananaLeaf: true,
        bananaProbability: 0.98,
        invalidProbability: 0.02,
        threshold: 0.9,
        modelVersion: 'agrovida-filtro-v1',
        elapsed: Duration(milliseconds: 70),
      ),
      confidenceThreshold: 0.95,
    );

class _Servidor extends http.BaseClient {
  bool enLinea = false;
  bool perderRespuesta = false;
  final ids = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!enLinea) throw http.ClientException('Sin internet');
    final multipart = request as http.MultipartRequest;
    ids.add(request.headers['Idempotency-Key']!);
    expect(multipart.files.single.filename, 'captura.jpg');
    final datos = jsonDecode(multipart.fields['datos']!) as Map;
    expect(datos['foto']['parcela_public_id'], 'parcela-norte');
    expect(datos['diagnostico']['resultado_estado'], 'NO_CONCLUYENTE');
    await multipart.finalize().drain<void>();
    if (perderRespuesta) throw http.ClientException('La respuesta se perdió');
    return http.StreamedResponse(
      Stream.value(
        utf8.encode(
          jsonEncode({
            'success': true,
            'data': {
              'foto': {'publicId': 'foto-servidor'},
              'diagnostico': {'publicId': 'diagnostico-servidor'},
            },
          }),
        ),
      ),
      201,
    );
  }
}

class _DiagnosticosEnMemoria extends DiagnosticosLocal {
  _DiagnosticosEnMemoria(this.guardado)
    : super(
        usuarioPublicId: _usuario.publicId,
        trabajadorPublicId: _usuario.workerPublicId,
      );

  DiagnosticoGuardado guardado;

  @override
  Future<List<DiagnosticoGuardado>> leer() async => [guardado];

  @override
  Future<void> actualizar(DiagnosticoGuardado registro) async {
    guardado = registro;
  }
}
