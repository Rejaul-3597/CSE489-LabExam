import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config.dart';
import '../models/landmark.dart';
import '../utils/num_utils.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final bool network; // true = no connection / timeout

  const ApiException(this.message, {this.statusCode, this.network = false});

  /// Worth retrying later (offline or server trouble)?
  bool get retryable => network || (statusCode != null && statusCode! >= 500);

  @override
  String toString() => message;
}

class JobStatus {
  final int jobId;
  final String status; // pending | done | failed
  final double? distance;
  final String? error;
  const JobStatus(this.jobId, this.status, {this.distance, this.error});
}

class ApiClient {
  static const _timeout = Duration(seconds: 20);

  Uri _uri(String action, [Map<String, String> extra = const {}]) =>
      Uri.parse(AppConfig.apiUrl).replace(queryParameters: {
        'action': action,
        'key': AppConfig.apiKey,
        ...extra,
      });

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.',
          network: true);
    } on SocketException {
      throw const ApiException('No internet connection.', network: true);
    } on HandshakeException {
      throw const ApiException('Secure connection failed.', network: true);
    } on http.ClientException {
      throw const ApiException('Could not reach the server.', network: true);
    }
  }

  dynamic _decode(http.Response res) {
    dynamic body;
    try {
      body = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      body = null;
    }
    String? serverMsg;
    if (body is Map && body['error'] != null) {
      serverMsg = body['error'].toString();
    }
    final ok = res.statusCode >= 200 && res.statusCode < 300;
    if (ok && body != null && serverMsg == null) return body;

    final code = res.statusCode;
    if (code == 403) {
      throw ApiException('Invalid or expired API key.', statusCode: code);
    }
    if (code == 404) {
      throw ApiException(serverMsg ?? 'Not found on the server.',
          statusCode: code);
    }
    if (code == 400) {
      throw ApiException(serverMsg ?? 'The request was missing some data.',
          statusCode: code);
    }
    if (code >= 500) {
      throw ApiException('Server error ($code). Please try again later.',
          statusCode: code);
    }
    throw ApiException(serverMsg ?? 'Unexpected response from server.',
        statusCode: code);
  }

  // GET get_landmarks
  Future<List<Landmark>> getLandmarks() async {
    final res = await _guard(() => http.get(_uri('get_landmarks')));
    final body = _decode(res);
    if (body is! List) {
      throw const ApiException('Unexpected response from server.');
    }
    final out = <Landmark>[];
    for (final item in body) {
      if (item is! Map) continue;
      try {
        final map = Map<String, dynamic>.from(item);
        if (asInt(map['is_active'], 1) != 1) continue;
        out.add(Landmark.fromJson(map));
      } catch (_) {
        // Skip one broken item instead of crashing the whole list.
      }
    }
    return out;
  }

  // POST create_landmark  (multipart/form-data, NOT json)
  Future<int> createLandmark({
    required String title,
    required double lat,
    required double lon,
    File? image,
  }) async {
    final req = http.MultipartRequest('POST', _uri('create_landmark'));
    req.fields['title'] = title;
    req.fields['lat'] = lat.toString();
    req.fields['lon'] = lon.toString();
    if (image != null) {
      final type = await _detectImageType(image);
      req.files.add(await http.MultipartFile.fromPath(
        'image',
        image.path,
        filename: 'upload.${type.subtype == 'jpeg' ? 'jpg' : type.subtype}',
        contentType: type,
      ));
    }
    final res = await _guard(() async {
      final streamed = await req.send();
      return http.Response.fromStream(streamed);
    });
    final body = _decode(res);
    if (body is Map) return asInt(body['id']);
    return 0;
  }

  // POST delete_landmark (soft delete) - form-urlencoded
  Future<void> deleteLandmark(int id) async {
    final res = await _guard(
        () => http.post(_uri('delete_landmark'), body: {'id': '$id'}));
    _decode(res);
  }

  // POST restore_landmark - form-urlencoded
  Future<void> restoreLandmark(int id) async {
    final res = await _guard(
        () => http.post(_uri('restore_landmark'), body: {'id': '$id'}));
    _decode(res);
  }

  // POST visit_landmark (JSON) -> job_id. The distance is NOT in this reply.
  Future<int> visitLandmark(int landmarkId, double lat, double lon) async {
    final res = await _guard(() => http.post(
          _uri('visit_landmark'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'landmark_id': landmarkId,
            'user_lat': lat,
            'user_lon': lon,
          }),
        ));
    final body = _decode(res);
    if (body is Map && body['job_id'] != null) return asInt(body['job_id']);
    throw const ApiException('Server did not return a job id.');
  }

  // GET get_job_status
  Future<JobStatus> getJobStatus(int jobId) async {
    final res = await _guard(
        () => http.get(_uri('get_job_status', {'job_id': '$jobId'})));
    final body = _decode(res);
    if (body is! Map) {
      throw const ApiException('Unexpected response from server.');
    }
    final status = (body['status'] ?? 'pending').toString();
    return JobStatus(
      jobId,
      status,
      distance: body['distance'] == null ? null : asDouble(body['distance']),
      error: body['error']?.toString(),
    );
  }

  // Detect the real image type from the first bytes (jpeg/png/webp only).
  Future<MediaType> _detectImageType(File f) async {
    final bytes = <int>[];
    await for (final chunk in f.openRead(0, 12)) {
      bytes.addAll(chunk);
    }
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return MediaType('image', 'png');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 && // R
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46 && // F
        bytes[3] == 0x46 && // F
        bytes[8] == 0x57 && // W
        bytes[9] == 0x45 && // E
        bytes[10] == 0x42 && // B
        bytes[11] == 0x50) {
      // P
      return MediaType('image', 'webp');
    }
    return MediaType('image', 'jpeg');
  }
}
