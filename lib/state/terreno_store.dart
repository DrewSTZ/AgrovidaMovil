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
    ParcelaSyncRepository? remoteRepository,
  }) async {
    final generation = ++_generation;
    _workerPublicId = workerPublicId.trim().toLowerCase();
    _terrenos = const [];
    _cargando = true;
    _sincronizando = false;
    _error = null;
    _syncMessage = null;
    _lastSyncedAt = null;
    notifyListeners();

    try {
      final local = await _obtenerLocalesDelTrabajador();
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

    if (generation != _generation ||
        _workerPublicId.isEmpty ||
        remoteRepository == null) {
      return;
    }

    _sincronizando = true;
    notifyListeners();
    late final ParcelasListadoResult result;
    try {
      result = await remoteRepository.listar(workerPublicId: _workerPublicId);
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
      _syncMessage = result.message;
      _sincronizando = false;
      notifyListeners();
      return;
    }

    try {
      final repository = _repository;
      if (repository is TerrenoSyncRepository) {
        await (repository as TerrenoSyncRepository).sincronizarTrabajador(
          _workerPublicId,
          result.parcelas,
        );
        if (generation != _generation) return;
        _terrenos = await _obtenerLocalesDelTrabajador();
      } else {
        _terrenos = _filtrarDelTrabajador(result.parcelas);
      }
      _syncMessage = null;
      _lastSyncedAt = DateTime.now();
    } catch (_) {
      _syncMessage =
          'Las parcelas se consultaron, pero no se pudo actualizar la copia del teléfono.';
    } finally {
      if (generation == _generation) {
        _sincronizando = false;
        notifyListeners();
      }
    }
  }

  Future<void> cargar() async {
    final generation = ++_generation;
    _cargando = true;
    _error = null;
    notifyListeners();

    try {
      final terrenos = await _obtenerLocalesDelTrabajador();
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
    await _repository.crear(terrenoConTrabajador);
    await cargar();
  }

  Future<void> actualizar(Terreno terreno) async {
    final terrenoConTrabajador = _workerPublicId.isNotEmpty
        ? terreno.copyWith(trabajadorPublicId: _workerPublicId)
        : terreno;
    await _repository.actualizar(terrenoConTrabajador);
    await cargar();
  }

  Future<void> eliminar(int id) async {
    await _repository.eliminar(id);
    await cargar();
  }

  Future<List<Terreno>> _obtenerLocalesDelTrabajador() async {
    if (_workerPublicId.isEmpty) return _repository.obtenerTodos();

    final repository = _repository;
    if (repository is TerrenoPorTrabajadorRepository) {
      return (repository as TerrenoPorTrabajadorRepository)
          .obtenerPorTrabajador(_workerPublicId);
    }
    return _filtrarDelTrabajador(await _repository.obtenerTodos());
  }

  List<Terreno> _filtrarDelTrabajador(Iterable<Terreno> terrenos) {
    if (_workerPublicId.isEmpty) return List.unmodifiable(terrenos);
    return List.unmodifiable(
      terrenos.where(
        (terreno) =>
            terreno.trabajadorPublicId.trim().toLowerCase() == _workerPublicId,
      ),
    );
  }
}
