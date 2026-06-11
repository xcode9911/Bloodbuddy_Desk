import '../config/api_config.dart';

String resolveImageUrl(String? path) {
  if (path == null || path.isEmpty) return '';
  if (path.startsWith('http')) return path;
  final normalized = path.startsWith('/') ? path : '/$path';
  return '${ApiConfig.baseUrl}$normalized';
}
