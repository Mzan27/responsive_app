import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../config/app_config.dart';

class AppProductImage extends StatelessWidget {
  final String? imagePath;
  final BoxFit? fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final String? fallbackAsset;

  const AppProductImage({
    super.key,
    required this.imagePath,
    this.fit,
    this.width,
    this.height,
    this.borderRadius,
    this.fallbackAsset,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = AppConfig.resolveImageUrl(imagePath);
    final localFallback =
        fallbackAsset ?? AppConfig.resolveFallbackAsset(imagePath);
    final effectiveFit = fit ??
        (resolvedUrl.toLowerCase().endsWith('.png')
            ? BoxFit.contain
            : BoxFit.cover);

    Widget img;
    if (resolvedUrl.startsWith('data:image/')) {
      try {
        final base64Part = resolvedUrl.split(',').last;
        final bytes = base64Decode(base64Part);
        img = Image.memory(
          bytes,
          width: width,
          height: height,
          fit: effectiveFit,
          errorBuilder: (_, _, _) => Image.asset(
            localFallback,
            width: width,
            height: height,
            fit: BoxFit.contain,
          ),
        );
      } catch (_) {
        img = Image.asset(
          localFallback,
          width: width,
          height: height,
          fit: BoxFit.contain,
        );
      }
    } else {
      img = CachedNetworkImage(
        imageUrl: resolvedUrl,
        width: width,
        height: height,
        fit: effectiveFit,
        placeholder: (_, _) => const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        errorWidget: (_, _, _) => Image.asset(
          localFallback,
          width: width,
          height: height,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Center(
            child: Icon(Icons.image_not_supported_outlined, size: 36),
          ),
        ),
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: img);
    }
    return img;
  }
}
