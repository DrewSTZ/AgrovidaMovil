import '../models/terreno.dart';
import 'agrovida_database.dart';

abstract interface class TerrenoRepository {
  Future<List<Terreno>> obtenerTodos();

  Future<Terreno> crear(Terreno terreno);

  Future<void> actualizar(Terreno terreno);

  Future<void> eliminar(int id);
}

abstract interface class TerrenoPorTrabajadorRepository {
  Future<List<Terreno>> obtenerPorTrabajador(String workerPublicId);
}

abstract interface class TerrenoSyncRepository {
  Future<void> sincronizarTrabajador(
    String workerPublicId,
    List<Terreno> terrenos,
  );
}

class SqliteTerrenoRepository
    implements
        TerrenoRepository,
        TerrenoPorTrabajadorRepository,
        TerrenoSyncRepository {
  SqliteTerrenoRepository._();

  static final SqliteTerrenoRepository instance = SqliteTerrenoRepository._();

  @override
  Future<List<Terreno>> obtenerTodos() async {
    final db = await AgrovidaDatabase.instance.database;
    final rows = await db.query('terrenos', orderBy: 'creado_en DESC');
    return rows.map(Terreno.fromMap).toList(growable: false);
  }

  @override
  Future<List<Terreno>> obtenerPorTrabajador(String workerPublicId) async {
    final normalizedWorkerId = workerPublicId.trim().toLowerCase();
    if (normalizedWorkerId.isEmpty) return const [];

    final db = await AgrovidaDatabase.instance.database;
    final rows = await db.query(
      'terrenos',
      where: 'LOWER(trabajador_public_id) = ? AND asignacion_vigente = 1',
      whereArgs: [normalizedWorkerId],
      orderBy: 'creado_en DESC',
    );
    return rows.map(Terreno.fromMap).toList(growable: false);
  }

  @override
  Future<void> sincronizarTrabajador(
    String workerPublicId,
    List<Terreno> terrenos,
  ) async {
    final normalizedWorkerId = workerPublicId.trim().toLowerCase();
    if (normalizedWorkerId.isEmpty) {
      throw ArgumentError('El trabajador debe tener un identificador.');
    }

    final db = await AgrovidaDatabase.instance.database;
    await db.transaction((transaction) async {
      // Oculta las asignaciones retiradas sin perder observaciones ni actividades locales.
      await transaction.update(
        'terrenos',
        {'asignacion_vigente': 0},
        where: "LOWER(trabajador_public_id) = ? AND parcela_public_id <> ''",
        whereArgs: [normalizedWorkerId],
      );
      for (final terreno in terrenos) {
        final parcelaPublicId = terreno.parcelaPublicId.trim();
        if (parcelaPublicId.isEmpty) continue;

        final existing = await transaction.query(
          'terrenos',
          columns: const ['id'],
          where: 'LOWER(trabajador_public_id) = ? AND parcela_public_id = ?',
          whereArgs: [normalizedWorkerId, parcelaPublicId],
          limit: 1,
        );
        final localId = existing.isEmpty ? null : existing.first['id'] as int?;
        final synced = terreno.copyWith(
          id: localId,
          trabajadorPublicId: normalizedWorkerId,
          parcelaPublicId: parcelaPublicId,
        );
        final values = synced.toMap()
          ..remove('id')
          ..['asignacion_vigente'] = 1;

        if (localId == null) {
          await transaction.insert('terrenos', values);
        } else {
          await transaction.update(
            'terrenos',
            values,
            where: 'id = ?',
            whereArgs: [localId],
          );
        }
      }
    });
  }

  @override
  Future<Terreno> crear(Terreno terreno) async {
    final db = await AgrovidaDatabase.instance.database;
    final values = terreno.toMap()..remove('id');
    final id = await db.insert('terrenos', values);
    return terreno.copyWith(id: id);
  }

  @override
  Future<void> actualizar(Terreno terreno) async {
    final id = terreno.id;
    if (id == null) {
      throw ArgumentError('El terreno debe tener un identificador.');
    }

    final db = await AgrovidaDatabase.instance.database;
    final values = terreno.toMap()..remove('id');
    await db.update('terrenos', values, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> eliminar(int id) async {
    final db = await AgrovidaDatabase.instance.database;
    await db.delete('terrenos', where: 'id = ?', whereArgs: [id]);
  }
}
