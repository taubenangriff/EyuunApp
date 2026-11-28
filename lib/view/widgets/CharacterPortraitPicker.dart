import 'dart:io';
import 'dart:typed_data';

import 'package:eyuunapp/view/popup/ImageCropPopup.dart';
import 'package:eyuunapp/view/popup/PopupUtil.dart';
import 'package:cross_file_image/cross_file_image.dart';
import 'package:eyuunapp/services/ImageService.dart';
import 'package:eyuunapp/view/controller/CharacterImageController.dart';
import 'package:eyuunapp/view/controller/CharacterNameController.dart';
import 'package:eyuunapp/view/decoration/ArtDecoBoxDecoration.dart';
import 'package:eyuunapp/view/decoration/cornerPainters/ThickThinThickCornerPainter.dart';
import 'package:eyuunapp/view/decoration/linePainters/ThickThinThickLinePainter.dart';
import 'package:eyuuncore/controller/PickUpbringingController.dart';
import 'package:eyuuncore/GetIt.dart';
import 'package:eyuuncore/core/services/TextService.dart';
import 'package:eyuuncore/enums/PersonSize.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dropzone/flutter_dropzone.dart';
import 'package:eyuunapp/view/decoration/Brushes.dart';
import 'package:image_picker/image_picker.dart';
import 'package:oxygen/oxygen.dart';

class CharacterPortraitPicker extends StatefulWidget {
  final Entity character;
  final PickUpbringingController upbringingController;
  final CharacterImageController imageController;

  const CharacterPortraitPicker(
      {super.key,
      required this.character,
      required this.upbringingController,
      required this.imageController});

  @override
  State<CharacterPortraitPicker> createState() =>
      _CharacterPortraitPickerState();
}

class _CharacterPortraitPickerState extends State<CharacterPortraitPicker> {
  bool _dragging = false;
  late CharacterNameController _nameController;

  @override
  void initState() {
    _nameController = CharacterNameController(widget.character);
    super.initState();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var sizes = widget.upbringingController.getPossibleSizes();
    var textService = locator<TextService>();

    if (sizes.length == 1) {
      widget.upbringingController.selectedSize = sizes.first;
    }

    return Focus(
      autofocus: true,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: ArtDecoBoxDecoration(
                  cornerBuilder: (p) => ThickThinThickCornerPainter(p),
                  verticalLineBuilder: (p) => ThickThinThickLinePainter(p),
                  horizontalLineBuilder: (p) => ThickThinThickLinePainter(p),
                  paint: Brushes.goldSparkling()..strokeWidth = 1.25,
                  cornerSize: 5),
              child: SizedBox(
                width: 380,
                height: 380,
                child: InkWell(
                  onTap: () async {
                    final ImagePicker picker = ImagePicker();
                    final XFile? image =
                        await picker.pickImage(source: ImageSource.gallery);
                    if (image == null) {
                      return;
                    }
                    final bytes =
                        await prepareImageForCrop(await image.readAsBytes());
                    if (bytes == null) {
                      PopupUtil.showPopup('Unsupported image format');
                      return;
                    }
                    if (!context.mounted) return;
                    final cropped = await PopupUtil.largePopup<Uint8List>(
                      context,
                      header: textService.getText("image_crop_page_header"),
                      ImageCropPopup(imageBytes: bytes),
                    );
                    if (cropped == null) {
                      return;
                    }
                    setState(() {
                      widget.imageController.changeImage(XFile.fromData(
                        cropped,
                        mimeType: 'image/png',
                        name: 'portrait.png',
                      ));
                    });
                  },
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: _dragging
                          ? Border.all(color: Colors.orangeAccent, width: 2)
                          : null,
                      image: widget.imageController.hasImage()
                          ? DecorationImage(
                              image: widget.imageController.image!,
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: !widget.imageController.hasImage()
                        ? const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 48,
                                  color: Colors.white54,
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Tap to upload an image',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 350,
              child: TextField(
                controller: _nameController.textController,
                onSubmitted: (e) => _nameController.submit,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: 'Character Name',
                  filled: true,
                  fillColor: Colors.black.withOpacity(0.6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(height: 32),
            if (sizes.length > 0) ...{
              Divider(),
              SizedBox(height: 16),
              Text(
                textService.getText(sizes.length > 1
                        ? 'uitext_varsize_header'
                        : 'uitext_fixedsize_header') +
                    (sizes.length > 1
                        ? ""
                        : textService.getText(sizes.first.getTextKey())),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              )
            },
            if (sizes.length > 1) ...{
              SizedBox(height: 16),
              Text(locator<TextService>().getText('uitext_picksize_header')),
              SizedBox(height: 16),
              SegmentedButton<PersonSize>(
                multiSelectionEnabled: false,
                emptySelectionAllowed: true,
                segments: sizes
                    .map((size) => ButtonSegment(
                        value: size,
                        label: Text(textService.getText(size.getTextKey()))))
                    .toList(),
                selected: widget.upbringingController.selectedSize != null
                    ? {widget.upbringingController.selectedSize!}
                    : {},
                onSelectionChanged: (newSelection) {
                  setState(() {
                    if (newSelection.isNotEmpty) {
                      widget.upbringingController.selectedSize =
                          newSelection.first;
                    }
                  });
                },
              )
            }
          ],
        ),
      ),
    );
  }
}
