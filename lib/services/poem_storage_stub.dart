String? _memoryJson;

Future<String?> readStorageJson() async => _memoryJson;

Future<void> writeStorageJson(String jsonContent) async {
  _memoryJson = jsonContent;
}
