class AppConfig {
  static const String baseUrl = 'https://labs.anontech.info/cse489/exm3';
  static const String apiUrl = '$baseUrl/api.php';

  // Your personal key from the faculty. Change it here only.
  static const String apiKey = '24241303';

  // The API returns image paths like "uploads/abc.jpg".
  static String imageUrl(String path) {
    final p = path.trim();
    if (p.isEmpty) return '';
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    return '$baseUrl/${p.replaceFirst(RegExp(r'^/+'), '')}';
  }
}
