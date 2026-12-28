import 'dart:io';

File _resolveStorageFile() {
  final home = Platform.environment['APPDATA'] ??
      Platform.environment['HOME'] ??
      Directory.systemTemp.path;
  final dir = Directory('$home${Platform.pathSeparator}LyrixaStudio');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  final targetFile =
      File('${dir.path}${Platform.pathSeparator}poems_library.json');

  // Migrate legacy storage transparently if present
  if (!targetFile.existsSync()) {
    final legacyFile = File(
      '$home${Platform.pathSeparator}WWBoxPoetryStudio${Platform.pathSeparator}poems_library.json',
    );
    if (legacyFile.existsSync()) {
      try {
        legacyFile.copySync(targetFile.path);
      } catch (_) {}
    }
  }
  return targetFile;
}

Future<String?> readStorageJson() async {
  final file = _resolveStorageFile();
  if (!await file.exists()) return null;
  return file.readAsString();
}

Future<void> writeStorageJson(String jsonContent) async {
  final file = _resolveStorageFile();
  await file.writeAsString(jsonContent, flush: true);
}
