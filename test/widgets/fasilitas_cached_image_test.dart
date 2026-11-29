import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexpool/widgets/fasilitas_cached_image.dart';

void main() {
  testWidgets('invalid image URL immediately uses the supplied placeholder', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FasilitasCachedImage(
          imageUrl: 'not a valid image URL',
          cacheKey: null,
          width: 120,
          height: 80,
          fit: BoxFit.cover,
          placeholderBuilder: (_) => const Icon(Icons.image_not_supported),
        ),
      ),
    );

    expect(find.byIcon(Icons.image_not_supported), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
