import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;

class FasilitasCacheSnapshot {
  const FasilitasCacheSnapshot({
    required this.facilities,
    required this.hasSyncedData,
    required this.isComplete,
    required this.lastSyncedAt,
  });

  final List<Map<String, dynamic>> facilities;
  final bool hasSyncedData;
  final bool isComplete;
  final DateTime? lastSyncedAt;
}

class FasilitasLocalCache {
  FasilitasLocalCache._({
    sqflite.DatabaseFactory? databaseFactory,
    String? databasePath,
  }) : _databaseFactoryOverride = databaseFactory,
       _databasePathOverride = databasePath;

  static final FasilitasLocalCache instance = FasilitasLocalCache._();

  @visibleForTesting
  FasilitasLocalCache.forTesting({
    required sqflite.DatabaseFactory databaseFactory,
    required String databasePath,
  }) : this._(databaseFactory: databaseFactory, databasePath: databasePath);

  static const String databaseName = 'nexpool_local.db';
  static const String facilitiesTable = 'cached_facilities';
  static const String metadataTable = 'facility_cache_metadata';
  static const String _allScope = 'all';
  static const String _generationScope = '__generation__';
  static const List<String> _apiFields = [
    'id',
    'pool_id',
    'nama_fasilitas',
    'deskripsi',
    'gambar',
    'gambar_url',
    'jenis',
    'kedalaman',
    'usia',
    'status',
    'created_at',
    'updated_at',
  ];

  final sqflite.DatabaseFactory? _databaseFactoryOverride;
  final String? _databasePathOverride;

  sqflite.Database? _database;
  Future<sqflite.Database>? _openingDatabase;

  bool get _isSupportedPlatform =>
      _databaseFactoryOverride != null ||
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  bool get isSupported => _isSupportedPlatform;

  static List<Map<String, dynamic>> validateApiFacilities(
    List<dynamic> raw, {
    String? poolId,
  }) {
    final expectedPoolId = poolId?.trim();
    final ids = <int>{};
    final facilities = <Map<String, dynamic>>[];

    for (final item in raw) {
      if (item is! Map) {
        throw const FormatException('Item fasilitas API bukan object.');
      }

      final facility = Map<String, dynamic>.from(item);
      if (_apiFields.any((field) => !facility.containsKey(field))) {
        throw const FormatException('Field fasilitas API tidak lengkap.');
      }

      final idValue = facility['id'];
      final id = idValue is int ? idValue : int.tryParse('$idValue');
      final itemPoolId = facility['pool_id'];
      final name = facility['nama_fasilitas'];
      if (id == null ||
          id <= 0 ||
          !ids.add(id) ||
          itemPoolId is! String ||
          itemPoolId.trim().isEmpty ||
          (expectedPoolId != null &&
              expectedPoolId.isNotEmpty &&
              itemPoolId != expectedPoolId) ||
          name is! String ||
          name.trim().isEmpty) {
        throw const FormatException('Identitas fasilitas API tidak valid.');
      }

      final status = facility['status'];
      if (status != true && status != 1) {
        throw const FormatException(
          'API fasilitas mengandung data yang tidak aktif.',
        );
      }
      if (facility['jenis'] is! String ||
          facility['created_at'] is! String ||
          facility['updated_at'] is! String) {
        throw const FormatException('Field wajib fasilitas tidak valid.');
      }

      for (final field in _apiFields) {
        if (field == 'id' ||
            field == 'pool_id' ||
            field == 'nama_fasilitas' ||
            field == 'status') {
          continue;
        }
        final value = facility[field];
        if (value != null && value is! String) {
          throw FormatException(
            'Tipe field $field pada fasilitas tidak valid.',
          );
        }
      }

      facility['id'] = id;
      facility['pool_id'] = itemPoolId.trim();
      facility['status'] = true;
      facilities.add(facility);
    }

    return facilities;
  }

  Future<void> initialize() async {
    await _getDatabase();
  }

  Future<sqflite.Database?> _getDatabase() async {
    if (!_isSupportedPlatform) return null;
    final opened = _database;
    if (opened != null) return opened;

    final opening = _openingDatabase ??= _openDatabase();
    try {
      final database = await opening;
      _database = database;
      return database;
    } finally {
      if (identical(_openingDatabase, opening)) {
        _openingDatabase = null;
      }
    }
  }

  Future<sqflite.Database> _openDatabase() async {
    final factory = _databaseFactoryOverride ?? sqflite.databaseFactory;
    final path =
        _databasePathOverride ??
        p.join(await sqflite.getDatabasesPath(), databaseName);
    final database = await factory.openDatabase(
      path,
      options: sqflite.OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE $facilitiesTable (
              id INTEGER PRIMARY KEY,
              pool_id TEXT NOT NULL,
              nama_fasilitas TEXT NOT NULL,
              deskripsi TEXT,
              gambar TEXT,
              gambar_url TEXT,
              jenis TEXT NOT NULL,
              kedalaman TEXT,
              usia TEXT,
              status INTEGER NOT NULL,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL,
              cached_at TEXT NOT NULL
            )
          ''');
          await db.execute(
            'CREATE INDEX idx_cached_facilities_pool_id '
            'ON $facilitiesTable(pool_id)',
          );
          await db.execute('''
            CREATE TABLE $metadataTable (
              cache_scope TEXT PRIMARY KEY,
              synced_at TEXT NOT NULL,
              request_version INTEGER NOT NULL,
              is_complete INTEGER NOT NULL
            )
          ''');
        },
      ),
    );
    _log('Database initialized');
    return database;
  }

  Future<int?> beginSyncRequest() async {
    final db = await _getDatabase();
    if (db == null) return null;

    return db.transaction((txn) async {
      final rows = await txn.query(
        metadataTable,
        columns: ['request_version'],
        where: 'cache_scope = ?',
        whereArgs: [_generationScope],
        limit: 1,
      );
      final current = rows.isEmpty
          ? 0
          : (rows.first['request_version'] as int? ?? 0);
      final next = current + 1;
      await txn.insert(metadataTable, {
        'cache_scope': _generationScope,
        'synced_at': DateTime.now().toUtc().toIso8601String(),
        'request_version': next,
        'is_complete': 0,
      }, conflictAlgorithm: sqflite.ConflictAlgorithm.replace);
      return next;
    });
  }

  Future<List<Map<String, dynamic>>> getAllFacilities() async {
    final snapshot = await getCacheSnapshot();
    return snapshot.facilities;
  }

  Future<List<Map<String, dynamic>>> getFacilitiesByPoolId(
    String poolId,
  ) async {
    final snapshot = await getCacheSnapshot(poolId: poolId);
    return snapshot.facilities;
  }

  Future<FasilitasCacheSnapshot> getCacheSnapshot({String? poolId}) async {
    final normalizedPoolId = poolId?.trim();
    final db = await _getDatabase();
    if (db == null) {
      return const FasilitasCacheSnapshot(
        facilities: [],
        hasSyncedData: false,
        isComplete: false,
        lastSyncedAt: null,
      );
    }

    final facilityRows = await db.query(
      facilitiesTable,
      where: normalizedPoolId == null || normalizedPoolId.isEmpty
          ? null
          : 'pool_id = ?',
      whereArgs: normalizedPoolId == null || normalizedPoolId.isEmpty
          ? null
          : [normalizedPoolId],
      orderBy: 'nama_fasilitas COLLATE NOCASE',
    );
    final metadataRows = await db.query(
      metadataTable,
      where: 'cache_scope != ?',
      whereArgs: [_generationScope],
    );

    final scopeKey = normalizedPoolId == null || normalizedPoolId.isEmpty
        ? null
        : _poolScope(normalizedPoolId);
    final relevantMetadata = metadataRows.where((row) {
      final scope = row['cache_scope'];
      return scope == _allScope || scopeKey == null || scope == scopeKey;
    }).toList();
    final hasAllScope = relevantMetadata.any(
      (row) => row['cache_scope'] == _allScope,
    );
    final lastSyncedAt = _latestTimestamp(relevantMetadata);
    final facilities = facilityRows.map(_fromDatabaseRow).toList();

    _log(
      'READ: ${facilities.length} data lokal; '
      'pool_id=${normalizedPoolId?.isNotEmpty == true ? normalizedPoolId : "semua"}',
    );
    return FasilitasCacheSnapshot(
      facilities: facilities,
      hasSyncedData: relevantMetadata.isNotEmpty,
      isComplete: normalizedPoolId == null || normalizedPoolId.isEmpty
          ? hasAllScope &&
                relevantMetadata.any(
                  (row) =>
                      row['cache_scope'] == _allScope &&
                      row['is_complete'] == 1,
                )
          : hasAllScope || relevantMetadata.isNotEmpty,
      lastSyncedAt: lastSyncedAt,
    );
  }

  Future<DateTime?> getLastSyncTime({String? poolId}) async {
    final snapshot = await getCacheSnapshot(poolId: poolId);
    return snapshot.lastSyncedAt;
  }

  Future<bool> hasCompleteAllCache() async {
    final db = await _getDatabase();
    if (db == null) return false;
    final rows = await db.query(
      metadataTable,
      columns: ['is_complete'],
      where: 'cache_scope = ?',
      whereArgs: [_allScope],
      limit: 1,
    );
    return rows.isNotEmpty && rows.first['is_complete'] == 1;
  }

  Future<void> insertOrUpdateFacility(Map<String, dynamic> facility) async {
    final validated = validateApiFacilities([facility]).single;
    final db = await _getDatabase();
    if (db == null) return;
    await db.insert(
      facilitiesTable,
      _toDatabaseRow(validated),
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
    _log('WRITE: 1 fasilitas tersimpan');
  }

  Future<int> deleteUnavailableFacilities({
    required List<int> availableIds,
    String? poolId,
  }) async {
    final db = await _getDatabase();
    if (db == null) return 0;
    final normalizedPoolId = poolId?.trim();
    final wherePrefix = normalizedPoolId == null || normalizedPoolId.isEmpty
        ? ''
        : 'pool_id = ? AND ';
    final whereArgs = <Object?>[
      if (normalizedPoolId != null && normalizedPoolId.isNotEmpty)
        normalizedPoolId,
      ...availableIds,
    ];
    final notIn = availableIds.isEmpty
        ? '1 = 1'
        : 'id NOT IN (${List.filled(availableIds.length, '?').join(', ')})';
    final deleted = await db.delete(
      facilitiesTable,
      where: '$wherePrefix$notIn',
      whereArgs: whereArgs,
    );
    _log('DELETE: $deleted fasilitas lama yang dihapus');
    return deleted;
  }

  Future<bool> replaceCache({
    required List<Map<String, dynamic>> facilities,
    required int requestVersion,
    String? poolId,
  }) async {
    final normalizedPoolId = poolId?.trim();
    final scopeKey = normalizedPoolId == null || normalizedPoolId.isEmpty
        ? _allScope
        : _poolScope(normalizedPoolId);
    final validated = validateApiFacilities(
      facilities,
      poolId: normalizedPoolId,
    );
    final db = await _getDatabase();
    if (db == null) return false;
    final syncedAt = DateTime.now().toUtc().toIso8601String();

    final updated = await db.transaction((txn) async {
      final generationRows = await txn.query(
        metadataTable,
        columns: ['request_version'],
        where: 'cache_scope = ?',
        whereArgs: [_generationScope],
        limit: 1,
      );
      final latestRequestVersion = generationRows.isEmpty
          ? 0
          : (generationRows.first['request_version'] as int? ?? 0);
      if (latestRequestVersion > requestVersion) return false;

      final scopes = normalizedPoolId == null || normalizedPoolId.isEmpty
          ? null
          : {_allScope, scopeKey};
      final metadata = await txn.query(
        metadataTable,
        columns: ['cache_scope', 'request_version'],
        where: 'cache_scope != ?',
        whereArgs: [_generationScope],
      );
      final hasNewerWrite = metadata.any((row) {
        final scope = row['cache_scope'] as String?;
        final version = row['request_version'] as int? ?? 0;
        return (scopes == null || scopes.contains(scope)) &&
            version > requestVersion;
      });
      if (hasNewerWrite) return false;

      final where = normalizedPoolId == null || normalizedPoolId.isEmpty
          ? null
          : 'pool_id = ?';
      final whereArgs = normalizedPoolId == null || normalizedPoolId.isEmpty
          ? null
          : [normalizedPoolId];
      final deleted = await txn.delete(
        facilitiesTable,
        where: where,
        whereArgs: whereArgs,
      );
      _log('DELETE: $deleted fasilitas lama yang dihapus');

      for (final facility in validated) {
        await txn.insert(
          facilitiesTable,
          _toDatabaseRow(facility, cachedAt: syncedAt),
          conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
        );
      }

      if (scopeKey == _allScope) {
        await txn.delete(
          metadataTable,
          where: 'cache_scope != ? AND cache_scope != ?',
          whereArgs: [_generationScope, _allScope],
        );
      }
      await txn.insert(metadataTable, {
        'cache_scope': scopeKey,
        'synced_at': syncedAt,
        'request_version': requestVersion,
        'is_complete': scopeKey == _allScope ? 1 : 0,
      }, conflictAlgorithm: sqflite.ConflictAlgorithm.replace);
      return true;
    });

    if (updated) {
      _log('WRITE: ${validated.length} fasilitas tersimpan');
      _log('CACHE UPDATED');
    }
    return updated;
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    await db?.close();
  }

  Map<String, Object?> _toDatabaseRow(
    Map<String, dynamic> facility, {
    String? cachedAt,
  }) {
    return {
      'id': facility['id'] as int,
      'pool_id': facility['pool_id'] as String,
      'nama_fasilitas': facility['nama_fasilitas'] as String,
      'deskripsi': facility['deskripsi'] as String?,
      'gambar': facility['gambar'] as String?,
      'gambar_url': facility['gambar_url'] as String?,
      'jenis': facility['jenis'] as String,
      'kedalaman': facility['kedalaman'] as String?,
      'usia': facility['usia'] as String?,
      'status': facility['status'] == true ? 1 : 0,
      'created_at': facility['created_at'] as String,
      'updated_at': facility['updated_at'] as String,
      'cached_at': cachedAt ?? DateTime.now().toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> _fromDatabaseRow(Map<String, Object?> row) {
    return {...row, 'status': row['status'] == 1};
  }

  DateTime? _latestTimestamp(List<Map<String, Object?>> rows) {
    DateTime? latest;
    for (final row in rows) {
      final timestamp = DateTime.tryParse(row['synced_at']?.toString() ?? '');
      if (timestamp != null && (latest == null || timestamp.isAfter(latest))) {
        latest = timestamp;
      }
    }
    return latest;
  }

  String _poolScope(String poolId) => 'pool:$poolId';

  void _log(String message) {
    if (kDebugMode) {
      debugPrint('[SQLite Fasilitas] $message');
    }
  }
}
