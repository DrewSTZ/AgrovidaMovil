import 'dart:convert';
import 'dart:io';

import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/data/terreno_repository.dart';
import 'package:agrovida_movil/models/terreno.dart';
import 'package:agrovida_movil/models/trabajador_asignable.dart';
import 'package:agrovida_movil/screens/mapa/mapa_base_local.dart';
import 'package:agrovida_movil/screens/mapa_page.dart';
import 'package:agrovida_movil/state/terreno_creation.dart';
import 'package:agrovida_movil/state/terreno_store.dart';
import 'package:agrovida_movil/widgets/lote_editor_panel.dart';
import 'package:agrovida_movil/widgets/mapa_referencias_satelitales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('abre el mapa incluido sin solicitar teselas de internet', (
    tester,
  ) async {
    final store = TerrenoStore(MapTestRepository());
    addTearDown(store.dispose);

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MapaPage(terrenoStore: store)),
        ),
      );
      final capa = find.byType(VectorTileLayer);
      for (
        var intento = 0;
        intento < 100 && capa.evaluate().isEmpty;
        intento++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }

      expect(capa, findsOneWidget);
      expect(find.byType(TileLayer), findsNothing);
      expect(find.byType(PolygonLayer), findsOneWidget);
      expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  testWidgets('el mapa incluido sirve caminos de la capital y la costa', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final mapa = await MapaBaseLocal.cargar();
      addTearDown(mapa.dispose);

      for (final tile in [
        const TileKey(13, 2036, 3759),
        const TileKey(13, 2024, 3776),
      ]) {
        final respuesta = await mapa.load(tile);
        expect(respuesta, isA<TileResponseData>());
        final datos = gzip.decode((respuesta as TileResponseData).bytes);
        expect(latin1.decode(datos), contains('roads'));
      }
      expect(
        await mapa.load(const TileKey(13, 0, 0)),
        isA<TileResponseNotFound>(),
      );
    });
  });

  testWidgets(
    'dibuja, deshace, guarda y conserva la identidad visual del mapa',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
      addTearDown(tester.view.reset);
      final store = TerrenoStore(MapTestRepository());
      addTearDown(store.dispose);
      await store.configurarTrabajador(workerPublicId: _admin.workerPublicId);
      List<String>? asignados;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapaPage(
              terrenoStore: store,
              authenticatedUser: _admin,
              cargarAsignables: () async => const [
                TrabajadorAsignable(
                  publicId: 'trabajador-1',
                  nombre: 'Carlos',
                  correo: '',
                  usuario: 'cgomez',
                  rol: 'Trabajador',
                ),
                TrabajadorAsignable(
                  publicId: 'supervisor-1',
                  nombre: 'Ana',
                  correo: 'ana@example.com',
                  rol: 'Supervisor',
                ),
              ],
              onCreateTerreno:
                  (terreno, {required trabajadoresPublicIds}) async {
                    asignados = trabajadoresPublicIds;
                    await store.crear(terreno);
                    return const TerrenoCreationResult(
                      isSuccess: true,
                      message: 'Parcela registrada',
                    );
                  },
              tileProviderFactory: MapTestTiles.new,
            ),
            bottomNavigationBar: const SafeArea(
              top: false,
              child: SizedBox(height: 80),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delimitar área'));
      await tester.pumpAndSettle();
      FilledButton saveButton() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Guardar lote'),
      );
      LoteEditorPanel panel() =>
          tester.widget<LoteEditorPanel>(find.byType(LoteEditorPanel));
      expect(saveButton().onPressed, isNull);

      for (final point in [
        const Offset(85, 270),
        const Offset(275, 285),
        const Offset(195, 330),
      ]) {
        await tester.tapAt(point);
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(panel().puntos, 3);
      expect(panel().hectareas, greaterThan(0));
      expect(panel().perimetroMetros, greaterThan(0));
      expect(saveButton().onPressed, isNotNull);

      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(panel().puntos, 2);
      expect(saveButton().onPressed, isNull);
      await tester.tapAt(const Offset(195, 330));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Guardar lote'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre de la finca'),
        'Finca El Paraíso',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre del terreno'),
        'Lote norte',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Propietario o responsable'),
        'Responsable',
      );
      await tester.ensureVisible(find.text('Asignar parcela'));
      await tester.tap(find.text('Asignar parcela'));
      await tester.pumpAndSettle();
      final buscar = find.byKey(const ValueKey('buscar-cuenta-asignable'));
      await tester.enterText(buscar, 'cgomez');
      await tester.pumpAndSettle();
      expect(find.text('Ana'), findsNothing);
      expect(find.text('cgomez\nTrabajador'), findsOneWidget);
      await tester.tap(find.text('Carlos'));
      await tester.enterText(buscar, 'ana');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ana'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Crear terreno'));
      await tester.pumpAndSettle();
      // Esperar a que el aviso de guardado libere los controles del mapa.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(store.terrenos.single.limite.length, 3);
      expect(asignados, ['trabajador-1', 'supervisor-1']);
      expect(find.byType(LoteEditorPanel), findsNothing);

      Color savedColor() => tester
          .widget<PolygonLayer>(find.byType(PolygonLayer))
          .polygons
          .last
          .borderColor;
      final firstColor = savedColor();
      await store.actualizar(
        store.terrenos.single.copyWith(nombre: 'Lote renombrado'),
      );
      await tester.pumpAndSettle();
      expect(savedColor(), firstColor);

      await store.crear(store.terrenos.single.copyWith(nombre: 'Lote sur'));
      await tester.pumpAndSettle();
      final polygons = tester
          .widget<PolygonLayer>(find.byType(PolygonLayer))
          .polygons;
      expect(polygons[1].borderColor, polygons[3].borderColor);

      await tester.tap(find.text('Delimitar área'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(100, 300));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byTooltip('Cancelar delimitación'));
      await tester.pumpAndSettle();
      expect(find.byType(LoteEditorPanel), findsNothing);
      expect(store.terrenos.length, 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'alterna satélite con referencias sin perder cámara, dibujo ni proveedores',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.reset);
      final store = TerrenoStore(MapTestRepository());
      addTearDown(store.dispose);
      final providers = <MapTestTiles>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapaPage(
              terrenoStore: store,
              authenticatedUser: _admin,
              tileProviderFactory: () {
                final provider = MapTestTiles();
                providers.add(provider);
                return provider;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TileLayer), findsOneWidget);
      expect(find.byType(MapaReferenciasSatelitales), findsNothing);
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      final controller = map.mapController!;
      final initialCenter = controller.camera.center;
      controller.move(initialCenter, 19);
      await tester.pumpAndSettle();

      for (var cycle = 0; cycle < 3; cycle++) {
        await tester.tap(find.byTooltip('Usar satélite con nombres'));
        await tester.pumpAndSettle();
        final layers = tester.widgetList<TileLayer>(find.byType(TileLayer));
        expect(layers.length, 3);
        expect(layers.first.urlTemplate, contains('World_Imagery'));
        expect(
          layers.elementAt(1).urlTemplate,
          contains('World_Transportation'),
        );
        expect(
          layers.last.urlTemplate,
          contains('World_Boundaries_and_Places'),
        );
        expect(layers.map((layer) => layer.tileProvider).toSet().length, 3);
        expect(layers.every((layer) => layer.maxNativeZoom == 18), isTrue);
        expect(controller.camera.zoom, 18);
        expect(controller.camera.center, initialCenter);
        final children = tester
            .widget<FlutterMap>(find.byType(FlutterMap))
            .children;
        expect(
          children.indexWhere((child) => child is MapaReferenciasSatelitales),
          lessThan(children.indexWhere((child) => child is PolygonLayer)),
        );
        final references = providers.sublist(providers.length - 2);
        expect(
          references.every((provider) => provider.requests.isNotEmpty),
          isTrue,
        );
        expect(
          references.every((provider) => provider.disposeCount == 0),
          isTrue,
        );

        if (cycle == 0) {
          await tester.tap(find.text('Delimitar área'));
          await tester.pumpAndSettle();
          for (final point in [
            const Offset(85, 270),
            const Offset(275, 285),
            const Offset(195, 330),
          ]) {
            await tester.tapAt(point);
            await tester.pump(const Duration(milliseconds: 400));
          }
        }
        expect(
          tester.widget<LoteEditorPanel>(find.byType(LoteEditorPanel)).puntos,
          3,
        );
        await tester.tap(find.byTooltip('Attributions'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Límites y vías: Esri').hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byIcon(Icons.cancel_outlined));
        await tester.pumpAndSettle();
        // Redibujar el panel no crea nuevas conexiones para las referencias.
        expect(providers.length, 1 + (cycle + 1) * 2);
        await tester.tap(find.byTooltip('Usar mapa estándar'));
        await tester.pumpAndSettle();
        expect(find.byType(TileLayer), findsOneWidget);
        expect(
          tester.widget<TileLayer>(find.byType(TileLayer)).urlTemplate,
          contains('openstreetmap.org'),
        );
        expect(controller.camera.zoom, 18);
        expect(controller.camera.center, initialCenter);
        expect(
          tester.widget<LoteEditorPanel>(find.byType(LoteEditorPanel)).puntos,
          3,
        );
        expect(
          references.every((provider) => provider.disposeCount == 1),
          isTrue,
        );
        expect(providers.first.disposeCount, 0);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(providers.every((provider) => provider.disposeCount == 1), isTrue);
    },
  );

  testWidgets(
    'muestra el resumen seleccionado y protege terrenos de otros usuarios',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.reset);
      final store = TerrenoStore(MapTestRepository());
      addTearDown(store.dispose);
      await store.configurarTrabajador(workerPublicId: 'worker-own');
      final now = DateTime(2026, 9, 26);
      await store.crear(
        Terreno(
          trabajadorPublicId: 'worker-own',
          nombre: 'Lote propio',
          propietario: 'Andrea',
          latitud: 14.6349,
          longitud: -90.5069,
          creadoEn: now,
        ),
      );
      await store.crear(
        Terreno(
          trabajadorPublicId: 'worker-other',
          nombre: 'Lote compartido',
          propietario: 'Carlos',
          latitud: 15.15,
          longitud: -91.05,
          creadoEn: now.add(const Duration(minutes: 1)),
        ),
      );
      var openedList = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapaPage(
              terrenoStore: store,
              authenticatedUser: const AuthenticatedUser(
                workerPublicId: 'worker-own',
                username: 'andrea',
                email: 'andrea@agrovida.local',
                names: 'Andrea',
                lastNames: '',
                role: 'Trabajador',
              ),
              onOpenTerrains: () => openedList = true,
              iniciarDelimitacion: true,
              tileProviderFactory: MapTestTiles.new,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 terrenos visibles'), findsOneWidget);
      expect(find.text('Parcelas asignadas a tu cuenta'), findsOneWidget);
      expect(find.text('Delimitar área'), findsNothing);
      expect(find.byType(LoteEditorPanel), findsNothing);
      expect(find.text('Todas'), findsNothing);
      expect(find.bySemanticsLabel('Terreno Lote compartido'), findsNothing);
      await tester.tap(find.text('Ver lista'));
      expect(openedList, isTrue);

      await tester.tap(find.bySemanticsLabel('Terreno Lote propio'));
      await tester.pumpAndSettle();
      expect(find.text('Solo lectura'), findsOneWidget);
      expect(find.text('Editar terreno'), findsNothing);
      expect(find.text('Ver detalle'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

const _admin = AuthenticatedUser(
  workerPublicId: 'worker-admin',
  username: 'admin',
  email: 'admin@agrovida.local',
  names: 'Admin',
  lastNames: '',
  role: ' ADMINISTRADOR ',
);

/// Mosaicos transparentes: la prueba verifica el dibujo sin red ni caché real.
class MapTestTiles extends TileProvider {
  int disposeCount = 0;
  final requests = <String>[];
  final _image = MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    ),
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    assert(disposeCount == 0, 'No se debe reutilizar un proveedor cerrado.');
    requests.add(getTileUrl(coordinates, options));
    return _image;
  }

  @override
  void dispose() {
    disposeCount++;
    super.dispose();
  }
}

class MapTestRepository implements TerrenoRepository {
  final items = <Terreno>[];
  int _nextId = 1;

  @override
  Future<Terreno> crear(Terreno terreno) async {
    final saved = terreno.copyWith(id: _nextId++);
    items.add(saved);
    return saved;
  }

  @override
  Future<void> actualizar(Terreno terreno) async {
    items[items.indexWhere((item) => item.id == terreno.id)] = terreno;
  }

  @override
  Future<void> eliminar(int id) async =>
      items.removeWhere((item) => item.id == id);

  @override
  Future<List<Terreno>> obtenerTodos() async => List.of(items);
}
