import 'package:agrovida_movil/data/auth_repository.dart';
import 'package:agrovida_movil/data/terreno_repository.dart';
import 'package:agrovida_movil/models/terreno.dart';
import 'package:agrovida_movil/screens/terrenos_page.dart';
import 'package:agrovida_movil/state/terreno_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('alterna entre todos los terrenos y los de la sesión', (
    tester,
  ) async {
    final store = TerrenoStore(_MemoryTerrenoRepository());
    addTearDown(store.dispose);

    await store.crear(
      Terreno(
        trabajadorPublicId: 'worker-andree',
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
              role: 'Trabajador',
            ),
            onShowOnMap: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lote norte'), findsOneWidget);
    expect(find.text('Lote sur'), findsOneWidget);
    expect(find.text('Lote de María'), findsNothing);
    expect(find.byTooltip('Opciones del terreno'), findsNWidgets(2));

    await tester.tap(find.text('Todos'));
    await tester.pumpAndSettle();
    expect(find.text('Lote de María'), findsOneWidget);
    expect(find.byTooltip('Opciones del terreno'), findsNWidgets(3));

    await tester.tap(find.text('Mis terrenos'));
    await tester.pumpAndSettle();

    expect(find.text('Lote norte'), findsOneWidget);
    expect(find.text('Lote sur'), findsOneWidget);
    expect(find.text('Lote de María'), findsNothing);
    expect(find.text('Andree'), findsOneWidget);
    expect(find.text('2 terrenos'), findsOneWidget);
  });

  testWidgets(
    'agrupa por propietario aunque compartan trabajador y normaliza nombres',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = TerrenoStore(_MemoryTerrenoRepository());
      addTearDown(store.dispose);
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

Widget _terrainApp(TerrenoStore store) => MaterialApp(
  home: Scaffold(
    body: TerrenosPage(
      terrenoStore: store,
      authenticatedUser: const AuthenticatedUser(
        workerPublicId: 'worker-andree',
        username: 'andree',
        email: 'andree@agrovida.local',
        names: 'Andree',
        lastNames: '',
        role: 'Trabajador',
      ),
      onShowOnMap: (_) {},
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
