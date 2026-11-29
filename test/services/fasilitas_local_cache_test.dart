import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexpool/services/fasilitas_local_cache.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late FasilitasLocalCache cache;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('nexpool_facility_test_');
    cache = FasilitasLocalCache.forTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: p.join(directory.path, 'nexpool_local.db'),
    );
    await cache.initialize();
  });

  tearDown(() async {
    await cache.close();
    await directory.delete(recursive: true);
  });

  test(
    'stores facilities and reads them after reopening the database',
    () async {
      final requestVersion = await cache.beginSyncRequest();
      expect(requestVersion, isNotNull);
      expect(
        await cache.replaceCache(
          facilities: [facility(1, 'pool-a')],
          requestVersion: requestVersion!,
        ),
        isTrue,
      );

      final rows = await cache.getFacilitiesByPoolId('pool-a');
      expect(rows, hasLength(1));
      expect(rows.single['status'], isTrue);
      expect(rows.single['cached_at'], isA<String>());

      await cache.close();
      cache = FasilitasLocalCache.forTesting(
        databaseFactory: databaseFactoryFfi,
        databasePath: p.join(directory.path, 'nexpool_local.db'),
      );
      final reopenedRows = await cache.getFacilitiesByPoolId('pool-a');
      expect(reopenedRows.single['nama_fasilitas'], 'Fasilitas 1');
      expect(await cache.getLastSyncTime(poolId: 'pool-a'), isNotNull);
    },
  );

  test(
    'pool replacement preserves other pools and valid empty results sync',
    () async {
      final allRequest = await cache.beginSyncRequest();
      await cache.replaceCache(
        facilities: [facility(1, 'pool-a'), facility(2, 'pool-b')],
        requestVersion: allRequest!,
      );

      final poolRequest = await cache.beginSyncRequest();
      expect(
        await cache.replaceCache(
          facilities: const [],
          poolId: 'pool-a',
          requestVersion: poolRequest!,
        ),
        isTrue,
      );
      expect(await cache.getFacilitiesByPoolId('pool-a'), isEmpty);
      expect((await cache.getFacilitiesByPoolId('pool-b')).single['id'], 2);
      expect(await cache.getLastSyncTime(poolId: 'pool-a'), isNotNull);

      final emptyAllRequest = await cache.beginSyncRequest();
      expect(
        await cache.replaceCache(
          facilities: const [],
          requestVersion: emptyAllRequest!,
        ),
        isTrue,
      );
      expect(await cache.getAllFacilities(), isEmpty);
      expect(await cache.hasCompleteAllCache(), isTrue);
    },
  );

  test(
    'older all-pool response cannot overwrite a newer pool response',
    () async {
      final olderAllRequest = await cache.beginSyncRequest();
      final newerPoolRequest = await cache.beginSyncRequest();
      await cache.replaceCache(
        facilities: [facility(2, 'pool-b')],
        poolId: 'pool-b',
        requestVersion: newerPoolRequest!,
      );

      expect(
        await cache.replaceCache(
          facilities: [facility(1, 'pool-a')],
          requestVersion: olderAllRequest!,
        ),
        isFalse,
      );
      expect((await cache.getAllFacilities()).map((item) => item['pool_id']), [
        'pool-b',
      ]);
    },
  );

  test(
    'older pool response cannot overwrite a newer all-pool response',
    () async {
      final olderPoolRequest = await cache.beginSyncRequest();
      final newerAllRequest = await cache.beginSyncRequest();
      await cache.replaceCache(
        facilities: [facility(3, 'pool-c')],
        requestVersion: newerAllRequest!,
      );

      expect(
        await cache.replaceCache(
          facilities: [facility(1, 'pool-a')],
          poolId: 'pool-a',
          requestVersion: olderPoolRequest!,
        ),
        isFalse,
      );
      expect((await cache.getAllFacilities()).map((item) => item['pool_id']), [
        'pool-c',
      ]);
    },
  );

  test('a started newer request blocks an older cache write', () async {
    final olderRequest = await cache.beginSyncRequest();
    await cache.beginSyncRequest();

    expect(
      await cache.replaceCache(
        facilities: [facility(1, 'pool-a')],
        requestVersion: olderRequest!,
      ),
      isFalse,
    );
    expect(await cache.getAllFacilities(), isEmpty);
  });

  test(
    'rejects incomplete or mismatched API records before cache replacement',
    () async {
      expect(
        () => FasilitasLocalCache.validateApiFacilities([
          {'id': 1, 'pool_id': 'pool-a'},
        ]),
        throwsFormatException,
      );
      expect(
        () => FasilitasLocalCache.validateApiFacilities([
          facility(1, 'pool-b'),
        ], poolId: 'pool-a'),
        throwsFormatException,
      );
      expect(FasilitasLocalCache.validateApiFacilities(const []), isEmpty);
    },
  );

  test('does not open a database on unconfigured platforms', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final unsupportedCache = FasilitasLocalCache.instance;
      expect(unsupportedCache.isSupported, isFalse);
      expect(await unsupportedCache.beginSyncRequest(), isNull);
      expect((await unsupportedCache.getCacheSnapshot()).facilities, isEmpty);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('upserts by id and deletes rows absent from the latest scope', () async {
    await cache.insertOrUpdateFacility(facility(1, 'pool-a'));
    await cache.insertOrUpdateFacility({
      ...facility(1, 'pool-a'),
      'nama_fasilitas': 'Nama baru',
    });
    expect(
      (await cache.getFacilitiesByPoolId('pool-a')).single['nama_fasilitas'],
      'Nama baru',
    );

    await cache.insertOrUpdateFacility(facility(2, 'pool-a'));
    final deleted = await cache.deleteUnavailableFacilities(
      poolId: 'pool-a',
      availableIds: [2],
    );
    expect(deleted, 1);
    expect((await cache.getFacilitiesByPoolId('pool-a')).single['id'], 2);
  });
}

Map<String, dynamic> facility(int id, String poolId) => {
  'id': id,
  'pool_id': poolId,
  'nama_fasilitas': 'Fasilitas $id',
  'deskripsi': 'Deskripsi',
  'gambar': null,
  'gambar_url': null,
  'jenis': 'fasilitas',
  'kedalaman': null,
  'usia': null,
  'status': true,
  'created_at': '2026-11-29T00:00:00.000000Z',
  'updated_at': '2026-11-29T00:00:00.000000Z',
};
