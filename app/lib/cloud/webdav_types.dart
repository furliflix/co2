class CloudException implements Exception {
  const CloudException(this.message);

  final String message;

  @override
  String toString() => message;
}

class RemoteFile {
  const RemoteFile({required this.name, required this.size});

  final String name;
  final int size;
}
