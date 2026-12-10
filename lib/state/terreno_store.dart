import 'package:flutter/foundation.dart';

import '../data/parcela_repository.dart';
import '../data/terreno_repository.dart';
import '../models/terreno.dart';

class TerrenoStore extends ChangeNotifier {
  TerrenoStore(this._repository);

  final TerrenoRepository _repository;

  List<Terreno> _terrenos = const [];
  bool _cargando = false;
  bool _sincronizando = false;
  String? _error;
  String? _syncMessage;
  String _workerPublicId = '';
  bool _esAdministrador = false;
  ParcelaSyncRepository? _remoteRepository;
  DateTime? _lastSyncedAt;
  int _generation = 0;

  List<Terreno> get terrenos => List.unmodifiable(_terrenos);
  bool get cargando => _cargando;
  bool get sincronizando => _sincronizando;
  String? get error => _error;
  String? get syncMessage => _syncMessage;
  String get workerPublicId => _workerPublicId;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  Future<void> configurarTrabajador({
    required String workerPublicId,
    bool esAdministrador = false,
    ParcelaSyncRepository? remoteRepository,
  }) async {
    final generation = ++_generation;
    final workerId = workerPublicId.trim().toLowerCase();
    if (_workerPublicId != workerId || _esAdministrador != esAdministrador) {
      _lastSyncedAt = null;
    }
    _workerPublicId = workerId;
    _esAdministrador = esAdministrador;
    _remoteRepository = remoteRepository;
    _terrenos = const [];
    _cargando = workerId.isNotEmpty;
    _sincronizando = false;
    _error = null;
    _syncMessage = null;
    notifyListeners();
    if (workerId.isEmpty) return;

    try {
      final local = await _obtenerLocalesDelTrabajador(workerId);
      if (generation != _generation) return;
      _terrenos = local;
    } catch (_) {
      if (generation != _generation) return;
      _error = 'No se pudieron cargar las parcelas guardadas.';
    } finally {
      if (generation == _generation) {
        _cargando = false;
        notifyListeners();
      }
    }

    if (generation != _generation || remoteRepository == null) {
      return;
    }

    _sincronizando = true;
    notifyListeners();
    late final ParcelasListadoResult result;
    try {
      result = await remoteRepository.listar(workerPublicId: workerId);
    } catch (_) {
      if (generation != _generation) return;
      _syncMessage =
          'No se pudo consultar el servidor. Se muestran las parcelas guardadas.';
      _sincronizando = false;
      notifyListeners();
      return;
    }
    if (generation != _generation) return;

    if (!result.isSuccess) {
      _syncMessage =
          result.message ?? 'No se pudieron actualizar las parcelas.';
      _sincronizando = false;
      notifyListeners();
      return;
    }

    try {
      final asignadas = _filtrarDelTrabajador(result.parcelas, workerId)
          .map(
            (terreno) =>
                terreno.copyWith(accesoAdministrativo: esAdministrador),
          )
          .toList(growable: false);
      final repository = _repository;
      if (repository is TerrenoSyncRepository) {
        await (repository as TerrenoSyncRepository).sincronizarTrabajador(
          workerId,
          asignadas,
        );
        if (generation != _generation) return;
        final locales = await _obtenerLocalesDelTrabajador(workerId);
        if (generation != _generation) return;
        _terrenos = locales;
      } else {
        _terrenos = asignadas;
      }
      _syncMessage = null;
      _lastSyncedAt = DateTime.now();
    } catch (_) {
      if (generation != _generation) return;
      _syncMessage =
          'Las parcelas se consultaron, pero no se pudo actualizar la copia del teléfono.';
    } finally {
      if (generation == _generation) {
        _sincronizando = false;
        notifyListeners();
      }
    }
  }

  Future<void> refrescar() => configurarTrabajador(
    workerPublicId: _workerPublicId,
    esAdministrador: _esAdministrador,
    remoteRepository: _remoteRepository,
  );

  Future<void> cargar() async {
    final generation = ++_generation;
    _cargando = true;
    _sincronizando = false;
    _error = null;
    notifyListeners();

    try {
      final terrenos = await _obtenerLocalesDelTrabajador(_workerPublicId);
      if (generation != _generation) return;
      _terrenos = terrenos;
    } catch (_) {
      if (generation != _generation) return;
      _error = 'No se pudieron cargar los terrenos guardados.';
    } finally {
      if (generation == _generation) {
        _cargando = false;
        notifyListeners();
      }
    }
  }

  Future<void> crear(Terreno terreno) async {
    final terrenoConTrabajador =
        _workerPublicId.isNotEmpty && terreno.trabajadorPublicId.isEmpty
        ? terreno.copyWith(trabajadorPublicId: _workerPublicId)
        : terreno;
    await _repository.crear(
      terrenoConTrabajador.copyWith(accesoAdministrativo: _esAdministrador),
    );
    await cargar();
  }

  Future<void> actualizar(Terreno terreno) async {
    final terrenoConTrabajador =
        _workerPublicId.isNotEmpty && terreno.trabajadorPublicId.isEmpty
        ? terreno.copyWith(trabajadorPublicId: _workerPublicId)
        : terreno;
    await _repository.actualizar(terrenoConTrabajador);
    await cargar();
  }

  Future<void> eliminar(int id) async {
    await _repository.eliminar(id);
    await cargar();
  }

  Future<List<Terreno>> _obtenerLocalesDelTrabajador(String workerId) async {
    if (workerId.isEmpty) return const [];

    final repository = _repository;
    final terrenos = repository is TerrenoPorTrabajadorRepository
        ? await (repository as TerrenoPorTrabajadorRepository)
              .obtenerPorTrabajador(workerId)
        : await repository.obtenerTodos();
    return _filtrarDelTrabajador(terrenos, workerId);
  }

  List<Terreno> _filtrarDelTrabajador(
    Iterable<Terreno> terrenos,
    String workerId,
  ) {
    return List.unmodifiable(
      terrenos.where(
        (terreno) =>
            terreno.visiblePara(workerId, esAdministrador: _esAdministrador),
      ),
    );
  }
}
