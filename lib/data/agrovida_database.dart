import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AgrovidaDatabase {
  AgrovidaDatabase._();

  static final AgrovidaDatabase instance = AgrovidaDatabase._();

  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;

    final databasePath = join(await getDatabasesPath(), 'agrovida.db');
    final database = await openDatabase(
      databasePath,
      version: 13,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createTerrenosTable(db);
        await _createObservacionesTable(db);
        await _createActividadesTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createObservacionesTable(db);
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE terrenos ADD COLUMN limite_json TEXT NOT NULL DEFAULT \'[]\'',
          );
        }
        if (oldVersion < 4) {
          await _createActividadesTable(db);
        }
        if (oldVersion < 5) {
          await db.execute(
            "ALTER TABLE terrenos ADD COLUMN finca_nombre TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE terrenos ADD COLUMN finca_descripcion TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE terrenos ADD COLUMN descripcion TEXT NOT NULL DEFAULT ''",
          );
        }
        if (oldVersion < 6) {
          await db.execute(
            "ALTER TABLE terrenos ADD COLUMN parcela_public_id TEXT NOT NULL DEFAULT ''",
          );
        }
        if (oldVersion < 7) {
          await db.execute(
            "ALTER TABLE terrenos ADD COLUMN trabajador_public_id TEXT NOT NULL DEFAULT ''",
          );
        }
        if (oldVersion >= 4 && oldVersion < 8) {
          await db.execute(
            "ALTER TABLE actividades ADD COLUMN actividad_public_id TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE actividades ADD COLUMN parcela_public_id TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE actividades ADD COLUMN responsable_public_id TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE actividades ADD COLUMN titulo TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE actividades ADD COLUMN prioridad TEXT NOT NULL DEFAULT 'MEDIA'",
          );
        }
        if (oldVersion < 9) {
          await _createTerrenoWorkerIndexes(db);
        }
        if (oldVersion < 10) {
          await db.execute(
            'ALTER TABLE terrenos ADD COLUMN asignacion_vigente INTEGER NOT NULL DEFAULT 1',
          );
        }
        if (oldVersion < 11) {
          await db.execute(
            'ALTER TABLE terrenos ADD COLUMN trabajadores_asignados_json TEXT',
          );
          await db.execute(
            'ALTER TABLE terrenos ADD COLUMN acceso_administrativo INTEGER',
          );
        }
        if (oldVersion < 12) {
          await db.execute(
            'ALTER TABLE terrenos ADD COLUMN creador_parcela_json TEXT',
          );
        }
        if (oldVersion < 13) {
          await db.execute(
            'ALTER TABLE terrenos ADD COLUMN tiene_ciclo_activo INTEGER',
          );
        }
      },
    );
    _database = database;
    return database;
  }

  Future<void> _createTerrenosTable(Database db) async {
    await db.execute('''
      CREATE TABLE terrenos(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        parcela_public_id TEXT NOT NULL DEFAULT '',
        trabajador_public_id TEXT NOT NULL DEFAULT '',
        asignacion_vigente INTEGER NOT NULL DEFAULT 1,
        trabajadores_asignados_json TEXT,
        creador_parcela_json TEXT,
        acceso_administrativo INTEGER,
        tiene_ciclo_activo INTEGER,
        nombre TEXT NOT NULL,
        propietario TEXT NOT NULL,
        finca_nombre TEXT NOT NULL DEFAULT '',
        finca_descripcion TEXT NOT NULL DEFAULT '',
        descripcion TEXT NOT NULL DEFAULT '',
        latitud REAL NOT NULL,
        longitud REAL NOT NULL,
        creado_en TEXT NOT NULL,
        limite_json TEXT NOT NULL DEFAULT '[]'
      )
    ''');
    await _createTerrenoWorkerIndexes(db);
  }

  Future<void> _createTerrenoWorkerIndexes(Database db) async {
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_terrenos_trabajador
      ON terrenos(trabajador_public_id)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_terrenos_trabajador_parcela
      ON terrenos(trabajador_public_id, parcela_public_id)
    ''');
  }

  Future<void> _createObservacionesTable(Database db) async {
    await db.execute('''
      CREATE TABLE observaciones(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        terreno_id INTEGER NOT NULL,
        texto TEXT NOT NULL,
        creado_en TEXT NOT NULL,
        FOREIGN KEY (terreno_id) REFERENCES terrenos(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_observaciones_terreno
      ON observaciones(terreno_id)
    ''');
  }

  Future<void> _createActividadesTable(Database db) async {
    await db.execute('''
      CREATE TABLE actividades(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        actividad_public_id TEXT NOT NULL DEFAULT '',
        terreno_id INTEGER NOT NULL,
        parcela_public_id TEXT NOT NULL DEFAULT '',
        responsable_public_id TEXT NOT NULL DEFAULT '',
        tipo TEXT NOT NULL,
        titulo TEXT NOT NULL DEFAULT '',
        descripcion TEXT NOT NULL,
        prioridad TEXT NOT NULL DEFAULT 'MEDIA',
        estado TEXT NOT NULL,
        fecha TEXT NOT NULL,
        evidencia_ruta TEXT,
        creado_en TEXT NOT NULL,
        FOREIGN KEY (terreno_id) REFERENCES terrenos(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_actividades_terreno
      ON actividades(terreno_id)
    ''');
  }
}
