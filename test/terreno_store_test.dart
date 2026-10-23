import 'package:agrovida_movil/data/parcela_repository.dart';
import 'package:agrovida_movil/data/terreno_repository.dart';
import 'package:agrovida_movil/models/terreno.dart';
import 'package:agrovida_movil/state/terreno_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('crea, actualiza y elimina terrenos', () async {
    final repository = _MemoryTerrenoRepository();
    final store = TerrenoStore(repository);
    final original = Terreno(
      nombre: 'Parcela Norte',
      propietario: 'Andree',
      latitud: 14.6349,
      longitud: -90.5069,
      creadoEn: DateTime(2026, 8, 1),
    );

    await store.cargar();
    await store.crear(original);
    expect(store.terrenos, hasLength(1));
    expect(store.terrenos.single.nombre, 'Parcela Norte');

    final updated = store.terrenos.single.copyWith(nombre: 'Parcela Central');
    await store.actualizar(updated);
    expect(store.terrenos.single.nombre, 'Parcela Central');

    await store.eliminar(store.terrenos.single.id!);
    expect(store.terrenos, isEmpty);

    store.dispose();
  });

  test(
    'separa parcelas por trabajador y conserva la copia para uso local',
    () async {
      final repository = _MemoryTerrenoRepository();
      await repository.crear(_terreno('Local A', 'worker-a', 'parcela-a'));
      await repository.crear(_terreno('Local B', 'worker-b', 'parcela-b'));
      final remote = _MemoryParcelaSyncRepository([
        _terreno('Servidor A', 'worker-a', 'parcela-a'),
        _terreno('Nueva A', 'worker-a', 'parcela-a-2'),
      ]);
      final store = TerrenoStore(repository);

      await store.configurarTrabajador(
        workerPublicId: 'WORKER-A',
        remoteRepository: remote,
      );

      expect(remote.requestedWorkerId, 'worker-a');
      expect(store.terrenos.map((item) => item.nombre), {
        'Servidor A',
        'Nueva A',
      });
      expect(
        store.terrenos.every((item) => item.trabajadorPublicId == 'worker-a'),
        isTrue,
      );

      await store.configurarTrabajador(workerPublicId: 'worker-b');

      expect(store.terrenos, hasLength(1));
      expect(store.terrenos.single.nombre, 'Local B');
      expect(await repository.obtenerTodos(), hasLength(3));
      store.dispose();
    },
  );
}

Terreno _terreno(String nombre, String workerId, String parcelaId) {
  return Terreno(
    parcelaPublicId: parcelaId,
    trabajadorPublicId: workerId,
    nombre: nombre,
    propietario: 'Andree',
    latitud: 14.0,
    longitud: -91.0,
    creadoEn: DateTime(2026, 10, 18),
  );
}

class _MemoryTerrenoRepository
    implements
        TerrenoRepository,
        TerrenoPorTrabajadorRepository,
        TerrenoSyncRepository {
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

  @override
  Future<List<Terreno>> obtenerPorTrabajador(String workerPublicId) async {
    return _items
        .where((item) => item.trabajadorPublicId == workerPublicId)
        .toList();
  }

  @override
  Future<void> sincronizarTrabajador(
    String workerPublicId,
    List<Terreno> terrenos,
  ) async {
    for (final terreno in terrenos) {
      final index = _items.indexWhere(
        (item) =>
            item.trabajadorPublicId == workerPublicId &&
            item.parcelaPublicId == terreno.parcelaPublicId,
      );
      if (index < 0) {
        await crear(terreno.copyWith(trabajadorPublicId: workerPublicId));
      } else {
        _items[index] = terreno.copyWith(
          id: _items[index].id,
          trabajadorPublicId: workerPublicId,
        );
      }
    }
  }
}

class _MemoryParcelaSyncRepository implements ParcelaSyncRepository {
  _MemoryParcelaSyncRepository(this.parcelas);

  final List<Terreno> parcelas;
  String? requestedWorkerId;

  @override
  Future<ParcelasListadoResult> listar({required String workerPublicId}) async {
    requestedWorkerId = workerPublicId;
    return ParcelasListadoResult(isSuccess: true, parcelas: parcelas);
  }
}
