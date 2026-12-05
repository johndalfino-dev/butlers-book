import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app_state.dart';
import 'db.dart';
import 'models.dart';

/// Where photos live on the phone. Set once at startup.
class PhotoStore {
  PhotoStore._();
  static String dir = '';

  /// Web preview only: photos are kept in memory for the session.
  static final Map<String, Uint8List> webBytes = {};

  static Future<void> init() async {
    if (kIsWeb) return;
    final docs = await getApplicationDocumentsDirectory();
    dir = p.join(docs.path, 'photos');
    await Directory(dir).create(recursive: true);
  }

  static File file(String name) => File(p.join(dir, name));
}

/// Asks camera or gallery, copies the picture into the app, returns its file
/// name, or null if cancelled.
Future<String?> pickPhoto(BuildContext context, {ImageSource? source}) async {
  source ??= await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.photo_camera_outlined),
          title: const Text('Take a photo'),
          onTap: () => Navigator.pop(ctx, ImageSource.camera),
        ),
        ListTile(
          leading: const Icon(Icons.photo_library_outlined),
          title: const Text('Choose from gallery'),
          onTap: () => Navigator.pop(ctx, ImageSource.gallery),
        ),
      ]),
    ),
  );
  if (source == null) return null;
  final picked = await ImagePicker()
      .pickImage(source: source, maxWidth: 2400, maxHeight: 2400, imageQuality: 85);
  if (picked == null) return null;
  final ext = p.extension(picked.name).isEmpty ? '.jpg' : p.extension(picked.name);
  final name = '${newUid()}$ext';
  if (kIsWeb) {
    PhotoStore.webBytes[name] = await picked.readAsBytes();
  } else {
    await File(picked.path).copy(PhotoStore.file(name).path);
  }
  return name;
}

/// Full-size image for a stored photo.
Widget photoImage(String file, {BoxFit? fit, double? width, double? height, int? cacheWidth,
    ImageErrorWidgetBuilder? errorBuilder}) {
  if (kIsWeb) {
    final bytes = PhotoStore.webBytes[file];
    if (bytes == null) {
      return SizedBox(width: width, height: height, child: const Icon(Icons.image_outlined));
    }
    return Image.memory(bytes, fit: fit, width: width, height: height, cacheWidth: cacheWidth,
        errorBuilder: errorBuilder);
  }
  return Image.file(PhotoStore.file(file), fit: fit, width: width, height: height,
      cacheWidth: cacheWidth, errorBuilder: errorBuilder);
}

Widget photoThumb(String? file, {double size = 56, IconData fallback = Icons.image_outlined}) {
  final radius = BorderRadius.circular(8);
  if (file == null) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: const Color(0x14000000), borderRadius: radius),
        child: Icon(fallback),
      ),
    );
  }
  return ClipRRect(
    borderRadius: radius,
    child: photoImage(file,
        width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => SizedBox(width: size, height: size, child: Icon(fallback))),
  );
}

/// Horizontal strip of an owner's photos with an add button.
class PhotoStrip extends StatefulWidget {
  const PhotoStrip(
      {super.key, required this.state, required this.ownerType, required this.ownerId});
  final AppState state;
  final String ownerType;
  final int ownerId;

  @override
  State<PhotoStrip> createState() => _PhotoStripState();
}

class _PhotoStripState extends State<PhotoStrip> {
  List<Photo> _photos = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await widget.state.db.photos(widget.ownerType, widget.ownerId);
    if (mounted) setState(() => _photos = list);
  }

  Future<void> _add() async {
    final file = await pickPhoto(context);
    if (file == null) return;
    await widget.state.db.addPhoto(widget.ownerType, widget.ownerId, file);
    await widget.state.load();
    await _load();
  }

  void _view(Photo photo) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: 'Delete photo',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await widget.state.db.deletePhoto(photo.id!);
                if (kIsWeb) {
                  PhotoStore.webBytes.remove(photo.file);
                } else {
                  try {
                    await PhotoStore.file(photo.file).delete();
                  } catch (_) {}
                }
                await widget.state.load();
                await _load();
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ],
        ),
        body: InteractiveViewer(
          maxScale: 6,
          child: Center(child: photoImage(photo.file)),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final ph in _photos)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(onTap: () => _view(ph), child: photoThumb(ph.file, size: 120)),
            ),
          SizedBox(
            width: 120,
            child: OutlinedButton(
              onPressed: _add,
              child: const Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_a_photo_outlined),
                SizedBox(height: 4),
                Text('Add photo'),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
