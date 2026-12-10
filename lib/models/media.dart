import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

/// A movie or GIF this app saved to the phone.
class SavedMovie {
  SavedMovie({required this.file, required this.bytes, required this.modified});

  final File file;
  final int bytes;
  final DateTime modified;

  String get name => file.uri.pathSegments.last;

  String get sizeLabel {
    if (bytes > 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).round()} KB';
  }

  bool get isVideo => name.toLowerCase().endsWith('.mp4');
}

/// Finds and deletes the files this app saved.
class MediaStore {
  MediaStore._();

  static final MediaStore instance = MediaStore._();

  /// The folder the user sees on the phone, when the phone lets us write there.
  static const String phoneFolder = '/storage/emulated/0/Movies/FrameCode';

  final List<SavedMovie> movies = <SavedMovie>[];
  Directory? _folder;
  bool _asked = false;

  /// Asks once for the right to write in Movies on the phone.
  Future<void> askAccess() async {
    if (_asked || kIsWeb) return;
    _asked = true;
    try {
      if (!Platform.isAndroid) return;
      if (await Permission.storage.request().isGranted) return;
      if (await Permission.manageExternalStorage.request().isGranted) return;
    } catch (_) {
      return;
    }
  }

  Future<Directory?> folder() async {
    if (kIsWeb) return null;
    final Directory? cached = _folder;
    if (cached != null) return cached;
    try {
      final Directory phone = Directory(phoneFolder);
      if (!await phone.exists()) await phone.create(recursive: true);
      final File probe = File('${phone.path}/.write_test');
      await probe.writeAsString('ok');
      await probe.delete();
      _folder = phone;
      return phone;
    } catch (_) {
      // No permission for the public folder. Keep files inside the app.
    }
    try {
      final Directory base = await getApplicationDocumentsDirectory();
      final Directory local = Directory('${base.path}/FrameCode');
      if (!await local.exists()) await local.create(recursive: true);
      _folder = local;
      return local;
    } catch (_) {
      return null;
    }
  }

  Future<SavedMovie?> save(String name, List<int> bytes) async {
    final Directory? dir = await folder();
    if (dir == null) return null;
    final File file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    final SavedMovie movie = SavedMovie(
      file: file,
      bytes: bytes.length,
      modified: DateTime.now(),
    );
    movies.insert(0, movie);
    return movie;
  }

  Future<void> refresh() async {
    movies.clear();
    final Directory? dir = await folder();
    if (dir == null) return;
    try {
      await for (final FileSystemEntity entity in dir.list()) {
        if (entity is! File) continue;
        final String lower = entity.path.toLowerCase();
        if (!lower.endsWith('.gif') && !lower.endsWith('.mp4')) continue;
        final FileStat stat = await entity.stat();
        movies.add(
          SavedMovie(file: entity, bytes: stat.size, modified: stat.modified),
        );
      }
    } catch (_) {
      return;
    }
    movies.sort(
      (SavedMovie a, SavedMovie b) => b.modified.compareTo(a.modified),
    );
  }

  Future<void> delete(SavedMovie movie) async {
    try {
      if (await movie.file.exists()) await movie.file.delete();
    } catch (_) {
      return;
    }
    movies.removeWhere((SavedMovie m) => m.file.path == movie.file.path);
  }
}
