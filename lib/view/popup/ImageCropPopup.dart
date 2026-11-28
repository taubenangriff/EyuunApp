import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:eyuunapp/view/decoration/ArtDecoBoxDecoration.dart';
import 'package:eyuunapp/view/decoration/Brushes.dart';
import 'package:eyuunapp/view/decoration/cornerPainters/ThickThinThickCornerPainter.dart';
import 'package:eyuunapp/view/decoration/linePainters/ThickThinThickLinePainter.dart';
import 'package:eyuunapp/view/widgets/EyuunWidgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

/// Lets the user crop a square area out of [imageBytes].
/// Pops with the area resized to [outputSize] x [outputSize] as PNG bytes, or null if cancelled.
/// Top-level so it can run in a background isolate via [compute].
Uint8List? _toOutputPng(Uint8List cropped) {
  final decoded = img.decodeImage(cropped);
  if (decoded == null) return null;
  final resized = img.copyResize(
    decoded,
    width: ImageCropPopup.outputSize,
    height: ImageCropPopup.outputSize,
    interpolation: img.Interpolation.average,
  );
  return Uint8List.fromList(img.encodePng(resized));
}

Uint8List? _prepare(Uint8List bytes) {
  var decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  decoded = img.bakeOrientation(decoded);
  const maxSide = ImageCropPopup.maxSourceSize;
  if (decoded.width > maxSide || decoded.height > maxSide) {
    decoded = img.copyResize(
      decoded,
      width: decoded.width >= decoded.height ? maxSide : null,
      height: decoded.height > decoded.width ? maxSide : null,
      interpolation: img.Interpolation.average,
    );
  }
  return Uint8List.fromList(img.encodePng(decoded, level: 1));
}

/// Decodes [bytes] and downsizes them to at most [ImageCropPopup.maxSourceSize] per side,
/// off the UI thread. Returns null if the format is unsupported.
Future<Uint8List?> prepareImageForCrop(Uint8List bytes) =>
    compute(_prepare, bytes);

class ImageCropPopup extends StatefulWidget {
  static const int outputSize = 300;

  /// Larger sources are downscaled first; this is still ~4x the output size.
  static const int maxSourceSize = 1200;

  final Uint8List imageBytes;

  const ImageCropPopup({super.key, required this.imageBytes});

  @override
  State<ImageCropPopup> createState() => _ImageCropPopupState();
}

class _ImageCropPopupState extends State<ImageCropPopup> {
  final _controller = CropController();
  bool _cropping = false;

  Future<void> _onCropped(CropResult result) async {
    final png = switch (result) {
      CropSuccess(:final croppedImage) =>
        await compute(_toOutputPng, croppedImage),
      CropFailure() => null,
    };
    if (!mounted) return;
    if (png == null) {
      setState(() => _cropping = false);
      return;
    }
    Navigator.of(context).pop(png);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: ArtDecoBoxDecoration(
              cornerBuilder: (p) => ThickThinThickCornerPainter(p),
              verticalLineBuilder: (p) => ThickThinThickLinePainter(p),
              horizontalLineBuilder: (p) => ThickThinThickLinePainter(p),
              paint: Brushes.goldSparkling()..strokeWidth = 1.25,
              cornerSize: 5,
            ),
            child: SizedBox.expand(
              child: Crop(
                image: widget.imageBytes,
                controller: _controller,
                aspectRatio: 1,
                interactive: true,
                onCropped: _onCropped,
                baseColor: Colors.black,
                maskColor: Colors.black54,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_cropping)
          const SizedBox(
            width: 64,
            height: 64,
            child: Center(child: CircularProgressIndicator()),
          )
        else
          EyuunWidgets.circularFloatingActionButton(
            icon: Icons.check,
            radius: 64,
            addDeco: false,
            onPressed: () {
              setState(() => _cropping = true);
              _controller.crop();
            },
          ),
      ],
    );
  }
}
