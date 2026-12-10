import 'package:agrovida_movil/data/parcela_repository.dart';
import 'package:agrovida_movil/data/terreno_repository.dart';
import 'package:agrovida_movil/models/asignado_parcela.dart';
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

    await store.configurarTrabajador(workerPublicId: 'worker-a');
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
      await repository.crear(_terreno('Reasignada', 'worker-a', 'parcela-3'));
      await repository.crear(_terreno('Local B', 'worker-b', 'parcela-b'));
      final remote = _MemoryParcelaSyncRepository([
        _terreno('Servidor A', 'worker-a', 'parcela-a'),
        _terreno('Nueva A', 'worker-a', 'parcela-a-2'),
        _terreno('No asignada a A', 'worker-c', 'parcela-c'),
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

      await store.configurarTrabajador(workerPublicId: ' ');
      await store.cargar();
      expect(store.terrenos, isEmpty);

      await store.configurarTrabajador(workerPublicId: 'worker-b');

      expect(store.terrenos, hasLength(1));
      expect(store.terrenos.single.nombre, 'Local B');
      await store.configurarTrabajador(workerPublicId: 'worker-a');
      expect(store.terrenos.map((item) => item.nombre), {
        'Servidor A',
        'Nueva A',
      });
      expect(await repository.obtenerTodos(), hasLength(4));
      store.dispose();
    },
  );

  test(
    'el catálogo del administrador no da acceso a una cuenta de campo',
    () async {
      final asignada = _terreno(
        'Asignada a la cuenta',
        'worker-a',
        'propia',
        asignados: const [AsignadoParcela(publicId: 'worker-a')],
      );
      final otra = _terreno(
        'Asignada a otra cuenta',
        'worker-a',
        'ajena',
        asignados: const [AsignadoParcela(publicId: 'worker-b')],
      );
      final sinEquipo = _terreno('Catálogo general', 'worker-a', 'general');
      final remote = _MemoryParcelaSyncRepository([asignada, otra, sinEquipo]);
      final store = TerrenoStore(_MemoryTerrenoRepository());
      addTearDown(store.dispose);

      await store.configurarTrabajador(
        workerPublicId: 'worker-a',
        esAdministrador: true,
        remoteRepository: remote,
      );
      expect(store.terrenos.map((terreno) => terreno.parcelaPublicId), {
        'propia',
        'ajena',
        'general',
      });

      await store.configurarTrabajador(workerPublicId: 'worker-a');
      expect(store.terrenos.single.parcelaPublicId, 'propia');

      await store.configurarTrabajador(
        workerPublicId: 'worker-a',
        remoteRepository: remote,
      );
      expect(store.terrenos.map((terreno) => terreno.parcelaPublicId), {
        'propia',
        'general',
      });
    },
  );
}

Terreno _terreno(
  String nombre,
  String workerId,
  String parcelaId, {
  List<AsignadoParcela>? asignados,
}) {
  return Terreno(
    parcelaPublicId: parcelaId,
    trabajadorPublicId: workerId,
    trabajadoresAsignados: asignados,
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
  final Set<int> _ocultos = {};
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
        .where(
          (item) =>
              item.trabajadorPublicId == workerPublicId &&
              !_ocultos.contains(item.id),
        )
        .toList();
  }

  @override
  Future<void> sincronizarTrabajador(
    String workerPublicId,
    List<Terreno> terrenos,
  ) async {
    _ocultos.addAll(
      _items
          .where(
            (item) =>
                item.trabajadorPublicId == workerPublicId &&
                item.parcelaPublicId.isNotEmpty,
          )
          .map((item) => item.id!),
    );
    for (final terreno in terrenos) {
      final index = _items.indexWhere(
        (item) =>
            item.trabajadorPublicId == workerPublicId &&
            item.parcelaPublicId == terreno.parcelaPublicId,
      );
      if (index < 0) {
        await crear(terreno.copyWith(trabajadorPublicId: workerPublicId));
      } else {
        _ocultos.remove(_items[index].id);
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
