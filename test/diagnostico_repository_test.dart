import 'dart:convert';
import 'dart:io';

import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/data/diagnostico_repository.dart';
import 'package:agrovida_movil/models/banana_diagnosis.dart';
import 'package:agrovida_movil/models/banana_leaf_validation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test(
    'envía imagen y diagnóstico con el contrato multipart acordado',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'agrovida-diagnostico-',
      );
      addTearDown(() => temporaryDirectory.delete(recursive: true));
      final image = File('${temporaryDirectory.path}/hoja.jpg');
      await image.writeAsBytes(const [0xFF, 0xD8, 0xFF, 0xD9]);
      final client = _InspectingClient();
      const usuario = AuthenticatedUser(
        workerPublicId: 'trabajador-uuid',
        accessToken: 'token-diagnostico',
        username: 'usuario',
        email: '',
        names: 'Ana',
        lastNames: '',
        role: 'Trabajador',
      );
      AuthenticatedUser? sesion = usuario;
      final repository = HttpDiagnosticoApiRepository(
        client: client,
        sesionActual: () => sesion,
      );
      final capturedAt = DateTime.parse('2026-10-17T10:30:00-06:00');

      final upload = DiagnosticoUpload(
        workerPublicId: 'trabajador-uuid',
        parcelaPublicId: 'parcela-uuid',
        imagePath: image.path,
        imageName: 'hoja.jpg',
        origin: 'CAMARA',
        capturedAt: capturedAt,
        diagnosis: const BananaDiagnosisResult(
          label: BananaDiagnosisLabel.sigatoka,
          predictedLabel: BananaDiagnosisLabel.sigatoka,
          confidence: 0.957,
          probabilities: {
            BananaDiagnosisLabel.cordana: 0.039,
            BananaDiagnosisLabel.pestalotiopsis: 0,
            BananaDiagnosisLabel.sigatoka: 0.957,
            BananaDiagnosisLabel.saludable: 0.004,
          },
          modelVersion: 'agrovida-banano-yolov8n-cls-v1',
          elapsed: Duration(milliseconds: 185),
        ),
        leafValidation: const BananaLeafValidationResult(
          isBananaLeaf: true,
          bananaProbability: 0.962,
          invalidProbability: 0.038,
          threshold: 0.90,
          modelVersion: 'agrovida-banana-leaf-gate-v1',
          elapsed: Duration(milliseconds: 90),
        ),
        confidenceThreshold: 0.95,
        clientPublicId: '8ba038fa-316b-4d7f-85b4-bc5c515ea54a',
      );
      final result = await repository.crear(upload);

      expect(result.isSuccess, isTrue);
      expect(result.fotoPublicId, 'foto-uuid');
      expect(result.diagnosticoPublicId, 'diagnostico-uuid');
      final request = client.request;
      expect(request.headers['authorization'], 'Bearer ${usuario.accessToken}');
      expect(request.headers['idempotency-key'], upload.clientPublicId);
      expect(request.method, 'POST');
      expect(
        request.url.toString(),
        'https://breeding-brute-antirust.ngrok-free.dev/'
        'AgroVida/Mobile/MobileDiagnostics.php',
      );
      expect(request.files, hasLength(1));
      expect(request.files.single.field, 'imagen');
      expect(request.files.single.filename, 'hoja.jpg');

      final payload = Map<String, Object?>.from(
        jsonDecode(request.fields['datos']!) as Map,
      );
      expect(payload['accion'], 'crear');
      expect(payload['trabajador_public_id'], 'trabajador-uuid');
      final foto = Map<String, Object?>.from(payload['foto']! as Map);
      expect(foto['parcela_public_id'], 'parcela-uuid');
      expect(foto['ciclo_public_id'], isNull);
      expect(foto['origen'], 'CAMARA');
      expect(
        DateTime.parse(foto['fecha_captura']! as String).toUtc(),
        capturedAt.toUtc(),
      );
      final diagnostico = Map<String, Object?>.from(
        payload['diagnostico']! as Map,
      );
      expect(diagnostico['resultado_estado'], 'CONCLUYENTE');
      expect(diagnostico['clase_predicha'], 'SIGATOKA');
      expect(diagnostico['confianza'], 0.957);
      expect(diagnostico['umbral_confianza'], 0.95);
      expect(diagnostico['confianza_hoja_banano'], 0.962);
      expect(diagnostico['tiempo_inferencia_ms'], 185);
      expect(diagnostico['estado_revision'], 'PENDIENTE');
      expect(diagnostico['probabilidades'], {
        'cordana': 0.039,
        'pestalotiopsis': 0.0,
        'sigatoka': 0.957,
        'saludable': 0.004,
      });

      client.estado = 401;
      final vencida = await repository.crear(upload);
      expect(vencida.isSuccess, isFalse);
      expect(vencida.reintentable, isTrue);
      expect(vencida.confirmacionPendiente, isFalse);
      expect(client.request.headers['idempotency-key'], upload.clientPublicId);
      sesion = null;
      final anterior = await repository.crear(upload);
      expect(anterior.isSuccess, isFalse);
      expect(anterior.reintentable, isTrue);
      expect(client.requestCount, 2);
    },
  );

  test('no envía una imagen que no sea hoja de banano', () async {
    final client = _InspectingClient();
    final repository = HttpDiagnosticoApiRepository(client: client);
    final result = await repository.crear(
      DiagnosticoUpload(
        workerPublicId: 'trabajador-uuid',
        parcelaPublicId: 'parcela-uuid',
        imagePath: 'foto-inexistente.jpg',
        imageName: 'foto.jpg',
        origin: 'GALERIA',
        capturedAt: DateTime(2026, 10, 17),
        diagnosis: const BananaDiagnosisResult(
          label: BananaDiagnosisLabel.noConcluyente,
          predictedLabel: BananaDiagnosisLabel.sigatoka,
          confidence: 0.80,
          probabilities: {
            BananaDiagnosisLabel.cordana: 0.15,
            BananaDiagnosisLabel.pestalotiopsis: 0,
            BananaDiagnosisLabel.sigatoka: 0.80,
            BananaDiagnosisLabel.saludable: 0.05,
          },
          modelVersion: 'v1',
          elapsed: Duration.zero,
        ),
        leafValidation: const BananaLeafValidationResult(
          isBananaLeaf: false,
          bananaProbability: 0.20,
          invalidProbability: 0.80,
          threshold: 0.90,
          modelVersion: 'v1',
          elapsed: Duration.zero,
        ),
        confidenceThreshold: 0.95,
      ),
    );

    expect(result.isSuccess, isFalse);
    expect(client.requestCount, 0);
  });
}

class _InspectingClient extends http.BaseClient {
  late http.MultipartRequest request;
  int requestCount = 0;
  int estado = 201;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    this.request = request as http.MultipartRequest;
    final body = jsonEncode({
      'success': true,
      'message': 'Diagnóstico guardado',
      'data': {
        'foto': {'public_id': 'foto-uuid'},
        'diagnostico': {'public_id': 'diagnostico-uuid'},
      },
    });
    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      estado,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}
