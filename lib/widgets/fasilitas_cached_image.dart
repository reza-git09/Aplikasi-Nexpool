import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/fasilitas_image_cache.dart';

class FasilitasCachedImage extends StatelessWidget {
  const FasilitasCachedImage({
    required this.imageUrl,
    required this.cacheKey,
    required this.width,
    required this.height,
    required this.fit,
    required this.placeholderBuilder,
    super.key,
  });

  final String imageUrl;
  final String? cacheKey;
  final double width;
  final double height;
  final BoxFit fit;
  final WidgetBuilder placeholderBuilder;

  bool get _useDiskCache =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(imageUrl.trim());
    final validUrl =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.hasAuthority &&
        uri.host.isNotEmpty;
    if (!validUrl) {
      if (imageUrl.trim().isNotEmpty) {
        FasilitasImageCacheManager.logInvalidUrl();
      }
      return placeholderBuilder(context);
    }

    if (_useDiskCache && cacheKey != null) {
      return CachedNetworkImage(
        imageUrl: uri.toString(),
        cacheKey: cacheKey,
        cacheManager: FasilitasImageCacheManager.instance,
        width: width,
        height: height,
        fit: fit,
        placeholder: (context, url) => placeholderBuilder(context),
        errorWidget: (context, url, error) {
          FasilitasImageCacheManager.logImageFailure();
          return placeholderBuilder(context);
        },
      );
    }

    return Image.network(
      uri.toString(),
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (context, error, stackTrace) {
        FasilitasImageCacheManager.logImageFailure();
        return placeholderBuilder(context);
      },
    );
  }
}
