import 'dart:convert';

import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/data/terreno_repository.dart';
import 'package:agrovida_movil/models/asignado_parcela.dart';
import 'package:agrovida_movil/models/borradores_campo.dart';
import 'package:agrovida_movil/models/terreno.dart';
import 'package:agrovida_movil/models/trabajador_asignable.dart';
import 'package:agrovida_movil/screens/terrenos_page.dart';
import 'package:agrovida_movil/screens/terrenos/borradores_terrenos_page.dart';
import 'package:agrovida_movil/state/borradores_campo.dart';
import 'package:agrovida_movil/state/terreno_creation.dart';
import 'package:agrovida_movil/state/terreno_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'guarda offline una edición, la retoma y elimina el borrador al confirmar el servidor',
    (tester) async {
      final store = TerrenoStore(_MemoryTerrenoRepository());
      addTearDown(store.dispose);
      await store.configurarTrabajador(
        workerPublicId: 'worker-andree',
        esAdministrador: true,
      );
      await store.crear(
        _terrain('Lote norte', 'Ana', 1).copyWith(
          parcelaPublicId: 'parcela-norte',
          descripcion: 'Descripción anterior',
        ),
      );
      final borradores = _BorradoresEdicionEnMemoria();
      addTearDown(borradores.dispose);
      var intentos = 0;
      Future<TerrenoUpdateResult> publicar(
        Terreno original,
        Terreno editado, {
        required Future<bool> Function(Terreno, List<String>)
        confirmarConflictos,
      }) async {
        expect(original.nombre, 'Lote norte');
        expect(editado.parcelaPublicId, 'parcela-norte');
        expect(editado.descripcion, 'Descripción levantada en campo');
        if (++intentos == 1) {
          return const TerrenoUpdateResult(
            isSuccess: false,
            message: 'Servidor fuera de línea.',
          );
        }
        await store.actualizar(editado);
        return const TerrenoUpdateResult(
          isSuccess: true,
          message: 'Parcela actualizada.',
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TerrenosPage(
                terrenoStore: store,
                authenticatedUser: const AuthenticatedUser(
                  workerPublicId: 'worker-andree',
                  username: 'andree',
                  email: '',
                  names: 'Andree',
                  lastNames: '',
                  role: 'Administrador',
                ),
                onShowOnMap: (_) {},
                borradores: borradores,
                publicarEdicion: publicar,
                onOpenDrafts: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => BorradoresTerrenosPage(
                      borradores: borradores,
                      publicarEdicion: publicar,
                      registrar: (_, {required trabajadoresPublicIds}) async =>
                          throw StateError(
                            'La edición no debe crear otra parcela',
                          ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Opciones del terreno'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Descripción de la parcela'),
        'Descripción levantada en campo',
      );
      await tester.tap(find.text('Guardar borrador'));
      await tester.pumpAndSettle();
      expect(intentos, 0);
      expect(store.terrenos.single.descripcion, 'Descripción anterior');

      await tester.tap(find.text('Borradores (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edición de Lote norte'));
      await tester.pumpAndSettle();
      expect(find.text('Descripción levantada en campo'), findsOneWidget);
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();
      expect(
        find.text('Servidor fuera de línea. El borrador sigue guardado.'),
        findsOneWidget,
      );
      expect(borradores.terrenos, hasLength(1));
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();
      expect(intentos, 2);
      expect(
        store.terrenos.single.descripcion,
        'Descripción levantada en campo',
      );
      expect(borradores.terrenos, isEmpty);
    },
  );

  testWidgets(
    'el administrador ve el equipo y agrega personal sin reemplazarlo',
    (tester) async {
      final store = TerrenoStore(_MemoryTerrenoRepository());
      addTearDown(store.dispose);
      await store.configurarTrabajador(
        workerPublicId: 'worker-andree',
        esAdministrador: true,
      );
      await store.crear(
        Terreno(
          parcelaPublicId: 'parcela-norte',
          nombre: 'Lote norte',
          propietario: 'Finca Verde',
          latitud: 14.63,
          longitud: -90.50,
          creadoEn: DateTime(2026, 9, 1),
          trabajadoresAsignados: const [
            AsignadoParcela(
              publicId: 'carlos',
              nombre: 'Carlos Yoc',
              rol: 'Supervisor',
            ),
            AsignadoParcela(
              publicId: 'lucia',
              nombre: 'Lucía Pérez',
              rol: 'Trabajador',
            ),
          ],
        ),
      );
      var intentos = 0;
      await tester.pumpWidget(
        _terrainApp(
          store,
          role: 'Administrador',
          cargarAsignables: () async => const [
            TrabajadorAsignable(
              publicId: 'CARLOS',
              nombre: 'Carlos Yoc',
              correo: '',
              rol: 'Supervisor',
            ),
            TrabajadorAsignable(
              publicId: 'mateo',
              nombre: 'Mateo Silva',
              correo: '',
              rol: 'Trabajador',
            ),
            TrabajadorAsignable(
              publicId: 'admin',
              nombre: 'Otra administradora',
              correo: '',
              rol: 'Administrador',
            ),
          ],
          onAgregarPersonal: (parcela, ids) async {
            expect(parcela.parcelaPublicId, 'parcela-norte');
            expect(ids, ['mateo']);
            if (++intentos == 1) {
              return const TerrenoUpdateResult(
                isSuccess: false,
                message: 'El servidor rechazó la asignación.',
              );
            }
            await store.actualizar(
              Terreno.fromMap({
                ...parcela.toMap(),
                'trabajadores_asignados_json': jsonEncode([
                  ...parcela.trabajadoresAsignados!,
                  const AsignadoParcela(
                    publicId: 'mateo',
                    nombre: 'Mateo Silva',
                    rol: 'Trabajador',
                  ),
                ]),
              }),
            );
            return const TerrenoUpdateResult(
              isSuccess: true,
              message: 'Personal agregado a la parcela.',
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Todos'), findsOneWidget);
      expect(find.text('2 personas asignadas'), findsOneWidget);
      await tester.tap(find.text('Lote norte'));
      await tester.pumpAndSettle();

      expect(find.text('Personal asignado'), findsOneWidget);
      expect(find.text('Carlos Yoc'), findsOneWidget);
      expect(find.text('Supervisor'), findsOneWidget);
      expect(find.text('Lucía Pérez'), findsOneWidget);
      expect(find.text('Trabajador'), findsOneWidget);

      final agregar = find.widgetWithText(TextButton, 'Agregar personal');
      await tester.tap(agregar);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('cuenta-asignable-CARLOS')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('cuenta-asignable-admin')),
        findsNothing,
      );
      final confirmar = find.widgetWithText(FilledButton, 'Confirmar');
      expect(tester.widget<FilledButton>(confirmar).onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('cuenta-asignable-mateo')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar (1)'));
      await tester.pumpAndSettle();
      expect(find.text('El servidor rechazó la asignación.'), findsOneWidget);
      expect(find.text('Mateo Silva'), findsNothing);
      expect(store.terrenos.single.trabajadoresAsignados, hasLength(2));

      await tester.tap(agregar);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar (1)'));
      await tester.pumpAndSettle();
      expect(intentos, 2);
      expect(find.text('Mateo Silva'), findsOneWidget);
      expect(find.text('Carlos Yoc'), findsOneWidget);
      expect(store.terrenos.single.trabajadoresAsignados, hasLength(3));
    },
  );

  testWidgets('supervisión solo puede consultar sus parcelas asignadas', (
    tester,
  ) async {
    final store = TerrenoStore(_MemoryTerrenoRepository());
    addTearDown(store.dispose);
    await store.configurarTrabajador(workerPublicId: 'worker-andree');

    await store.crear(
      Terreno(
        trabajadorPublicId: 'worker-andree',
        parcelaPublicId: 'parcela-norte',
        nombre: 'Lote norte',
        propietario: 'Andree',
        latitud: 14.63,
        longitud: -90.50,
        creadoEn: DateTime(2026, 9, 1),
      ),
    );
    await store.crear(
      Terreno(
        trabajadorPublicId: 'worker-andree',
        nombre: 'Lote sur',
        propietario: 'Andree',
        latitud: 14.64,
        longitud: -90.51,
        creadoEn: DateTime(2026, 9, 2),
      ),
    );
    await store.crear(
      Terreno(
        trabajadorPublicId: 'worker-maria',
        nombre: 'Lote de María',
        propietario: 'María',
        latitud: 14.65,
        longitud: -90.52,
        creadoEn: DateTime(2026, 9, 3),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TerrenosPage(
            terrenoStore: store,
            authenticatedUser: const AuthenticatedUser(
              workerPublicId: 'worker-andree',
              username: 'andree',
              email: 'andree@agrovida.local',
              names: 'Andree',
              lastNames: '',
              role: 'Supervisor',
            ),
            onShowOnMap: (_) {},
            onStartDelimitation: () => fail('Un supervisor no puede delimitar'),
            cargarAsignables: () async =>
                fail('Un supervisor no puede cargar el selector'),
            onAgregarPersonal: (_, _) async =>
                fail('Un supervisor no puede asignar personal'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lote norte'), findsOneWidget);
    expect(find.text('Lote sur'), findsOneWidget);
    expect(find.text('Lote de María'), findsNothing);
    expect(find.byTooltip('Opciones del terreno'), findsNWidgets(2));

    expect(find.text('Todos'), findsNothing);
    expect(find.text('Nuevo terreno'), findsNothing);
    expect(find.text('Andree'), findsOneWidget);
    expect(find.text('2 terrenos'), findsOneWidget);
    await tester.tap(find.byTooltip('Opciones del terreno').first);
    await tester.pumpAndSettle();
    expect(find.text('Ver en mapa'), findsOneWidget);
    expect(find.text('Editar'), findsNothing);
    expect(find.text('Eliminar'), findsNothing);
    Navigator.of(tester.element(find.text('Ver en mapa'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lote norte'));
    await tester.pumpAndSettle();
    expect(find.text('Personal asignado'), findsOneWidget);
    expect(find.text('Agregar personal'), findsNothing);
  });

  testWidgets(
    'agrupa por propietario aunque compartan trabajador y normaliza nombres',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = TerrenoStore(_MemoryTerrenoRepository());
      addTearDown(store.dispose);
      await store.configurarTrabajador(workerPublicId: 'worker-andree');
      await store.crear(_terrain('Lote alfa', ' andree   sánchez ', 1));
      await store.crear(_terrain('Lote delta', 'Andree Sánchez', 2));
      await store.crear(_terrain('Lote este', 'María López', 3));

      await tester.pumpWidget(_terrainApp(store));
      await tester.pumpAndSettle();

      expect(find.text('Andree Sánchez'), findsOneWidget);
      expect(find.text('María López'), findsOneWidget);
      expect(find.text('2 terrenos'), findsOneWidget);
      expect(find.text('1 terreno'), findsOneWidget);
      expect(find.byTooltip('Opciones del terreno'), findsNWidgets(3));
      expect(
        tester.getTopLeft(find.text('Andree Sánchez')).dy,
        lessThan(tester.getTopLeft(find.text('Lote delta')).dy),
      );
      expect(
        tester.getTopLeft(find.text('María López')).dy,
        greaterThan(tester.getTopLeft(find.text('Lote alfa')).dy),
      );

      await tester.enterText(find.byType(TextField), '  ANDREE   SÁNCHEZ ');
      await tester.pumpAndSettle();

      expect(find.text('Lote alfa'), findsOneWidget);
      expect(find.text('Lote delta'), findsOneWidget);
      expect(find.text('María López'), findsNothing);
      expect(find.text('Lote este'), findsNothing);
      expect(find.text('2 terrenos'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'este');
      await tester.pumpAndSettle();

      expect(find.text('Lote este'), findsOneWidget);
      expect(find.text('María López'), findsOneWidget);
      expect(find.text('1 terreno'), findsOneWidget);
      expect(find.text('Andree Sánchez'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Terreno _terrain(String name, String owner, int day) => Terreno(
  trabajadorPublicId: 'worker-andree',
  nombre: name,
  propietario: owner,
  fincaNombre: 'Finca central',
  latitud: 14.63,
  longitud: -90.50,
  creadoEn: DateTime(2026, 9, day),
  limite: const [
    PuntoBorde(latitud: 14.63, longitud: -90.50),
    PuntoBorde(latitud: 14.64, longitud: -90.50),
    PuntoBorde(latitud: 14.63, longitud: -90.51),
  ],
);

Widget _terrainApp(
  TerrenoStore store, {
  String role = 'Trabajador',
  CargarTrabajadoresAsignables? cargarAsignables,
  AgregarPersonalTerreno? onAgregarPersonal,
}) => MaterialApp(
  home: Scaffold(
    body: TerrenosPage(
      terrenoStore: store,
      authenticatedUser: AuthenticatedUser(
        workerPublicId: 'worker-andree',
        username: 'andree',
        email: 'andree@agrovida.local',
        names: 'Andree',
        lastNames: '',
        role: role,
      ),
      onShowOnMap: (_) {},
      cargarAsignables: cargarAsignables,
      onAgregarPersonal: onAgregarPersonal,
    ),
  ),
);

class _MemoryTerrenoRepository implements TerrenoRepository {
  final List<Terreno> _items = [];
  int _nextId = 1;

  @override
  Future<void> actualizar(Terreno terreno) async {
    final index = _items.indexWhere((item) => item.id == terreno.id);
    _items[index] = terreno;
  }

  @override
  Future<Terreno> crear(Terreno terreno) async {
    final created = terreno.copyWith(id: _nextId++);
    _items.add(created);
    return created;
  }

  @override
  Future<void> eliminar(int id) async {
    _items.removeWhere((item) => item.id == id);
  }

  @override
  Future<List<Terreno>> obtenerTodos() async => List.of(_items);
}

class _BorradoresEdicionEnMemoria extends ChangeNotifier
    implements BorradoresCampo {
  BorradorTerreno? _edicion;

  @override
  final listo = Future<void>.value();
  @override
  bool get cargando => false;
  @override
  String? get error => null;
  @override
  List<BorradorTerreno> get terrenos => [?_edicion];

  @override
  BorradorTerreno? edicionTerreno(String parcelaPublicId) =>
      _edicion?.terreno.parcelaPublicId == parcelaPublicId ? _edicion : null;

  @override
  Future<void> guardarEdicionTerreno({
    required Terreno original,
    required Terreno cambios,
  }) async {
    _edicion = BorradorTerreno(
      id: 'edicion-1',
      terreno: cambios,
      original: original,
      asignados: const [],
    );
    notifyListeners();
  }

  @override
  Future<void> eliminarTerreno(String id) async {
    if (_edicion?.id == id) _edicion = null;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
