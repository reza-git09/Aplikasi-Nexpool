import 'package:flutter_test/flutter_test.dart';
import 'package:nexpool/services/fasilitas_image_cache.dart';

void main() {
  test('cache key remains stable for the same image version', () {
    final first = FasilitasImageCacheManager.cacheKeyFor(
      imageUrl: 'https://nexpool.my.id/storage/fasilitas/pool.jpg',
      facilityId: '42',
      updatedAt: '2026-11-29T08:30:00.000000Z',
    );
    final second = FasilitasImageCacheManager.cacheKeyFor(
      imageUrl: 'https://nexpool.my.id/storage/fasilitas/pool.jpg',
      facilityId: '42',
      updatedAt: '2026-11-29T08:30:00Z',
    );

    expect(first, isNotNull);
    expect(first, second);
  });

  test('cache key changes when the image URL or updated_at changes', () {
    final original = FasilitasImageCacheManager.cacheKeyFor(
      imageUrl: 'https://nexpool.my.id/storage/fasilitas/old.jpg',
      facilityId: '42',
      updatedAt: '2026-11-29T08:30:00Z',
    );
    final changedUrl = FasilitasImageCacheManager.cacheKeyFor(
      imageUrl: 'https://nexpool.my.id/storage/fasilitas/new.jpg',
      facilityId: '42',
      updatedAt: '2026-11-29T08:30:00Z',
    );
    final changedTimestamp = FasilitasImageCacheManager.cacheKeyFor(
      imageUrl: 'https://nexpool.my.id/storage/fasilitas/old.jpg',
      facilityId: '42',
      updatedAt: '2026-11-29T09:30:00Z',
    );

    expect(changedUrl, isNot(original));
    expect(changedTimestamp, isNot(original));
  });

  test('invalid image URLs do not receive a cache key', () {
    expect(
      FasilitasImageCacheManager.cacheKeyFor(
        imageUrl: 'not an image url',
        facilityId: '42',
        updatedAt: 'invalid timestamp',
      ),
      isNull,
    );
    expect(
      FasilitasImageCacheManager.cacheKeyFor(
        imageUrl: 'file:///local/image.jpg',
        facilityId: '42',
      ),
      isNull,
    );
  });
}
