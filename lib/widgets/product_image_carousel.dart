import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

class ProductImageCarousel extends StatefulWidget {
  final List<String> images;
  final double height;
  final BoxFit fit;

  const ProductImageCarousel({
    super.key,
    required this.images,
    this.height = 150,
    this.fit = BoxFit.cover,
  });

  @override
  State<ProductImageCarousel> createState() => _ProductImageCarouselState();
}

class _ProductImageCarouselState extends State<ProductImageCarousel> {
  int _index = 0;
  late List<Uint8List?> _decodedImages;

  @override
  void initState() {
    super.initState();
    _decodedImages = _decodeImages(widget.images);
  }

  @override
  void didUpdateWidget(covariant ProductImageCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.images, widget.images)) {
      _decodedImages = _decodeImages(widget.images);
      _index = 0;
    }
  }

  List<Uint8List?> _decodeImages(List<String> images) {
    return images.map((image) {
      try {
        return base64Decode(image);
      } on FormatException {
        return null;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: const Center(child: Icon(Icons.inventory_2_outlined, size: 42)),
      );
    }

    return SizedBox(
      height: widget.height,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          PageView.builder(
            itemCount: widget.images.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) {
              final image = _decodedImages[index];
              if (image == null) {
                return const Center(
                    child: Icon(Icons.broken_image_outlined, size: 42));
              }
              return Image.memory(
                image,
                fit: widget.fit,
                width: double.infinity,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image_outlined, size: 42),
                ),
              );
            },
          ),
          if (widget.images.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  widget.images.length,
                  (index) => Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: index == _index ? Colors.white : Colors.white54,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
