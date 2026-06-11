import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// Image picking and multipart upload helpers for macOS/desktop.
class ImageUploadHelper {
  ImageUploadHelper._();

  static const allowedExtensions = ['jpg', 'jpeg', 'png', 'webp'];

  static Future<String?> pickImagePath() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
      allowMultiple: false,
      withData: false,
    );
    return result?.files.single.path;
  }

  static Future<http.MultipartFile> multipartFile(
    String field,
    String path,
  ) async {
    final ext = _extension(path);
    return http.MultipartFile.fromPath(
      field,
      path,
      filename: 'upload.$ext',
      contentType: _mediaType(ext),
    );
  }

  static String parseUploadError(
    String body, [
    String fallback = 'Upload failed',
  ]) {
    if (body.isEmpty) return fallback;
    try {
      final data = jsonDecode(body);
      if (data is Map) {
        return (data['message'] ?? data['error'] ?? fallback).toString();
      }
    } catch (_) {}
    return body;
  }

  static String _extension(String path) {
    final dot = path.lastIndexOf('.');
    if (dot == -1) return 'png';
    return path.substring(dot + 1).toLowerCase();
  }

  static MediaType _mediaType(String ext) {
    return switch (ext) {
      'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
      'webp' => MediaType('image', 'webp'),
      _ => MediaType('image', 'png'),
    };
  }
}
