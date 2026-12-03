import '../utils/num_utils.dart';

class Visit {
  static const queued = 'queued'; // saved locally, not sent yet (offline)
  static const pending = 'pending'; // sent, server job not finished
  static const done = 'done'; // distance received
  static const failed = 'failed';

  final int? localId;
  final int landmarkId;
  final String landmarkTitle;
  final double userLat;
  final double userLon;
  final int createdAt; // millisecondsSinceEpoch
  final String status;
  final int? jobId;
  final double? distance;
  final String? error;

  const Visit({
    this.localId,
    required this.landmarkId,
    required this.landmarkTitle,
    required this.userLat,
    required this.userLon,
    required this.createdAt,
    required this.status,
    this.jobId,
    this.distance,
    this.error,
  });

  bool get isResolved => status == done || status == failed;

  factory Visit.fromMap(Map<String, Object?> m) => Visit(
        localId: asInt(m['local_id']),
        landmarkId: asInt(m['landmark_id']),
        landmarkTitle: (m['landmark_title'] ?? '').toString(),
        userLat: asDouble(m['user_lat']),
        userLon: asDouble(m['user_lon']),
        createdAt: asInt(m['created_at']),
        status: (m['status'] ?? queued).toString(),
        jobId: m['job_id'] == null ? null : asInt(m['job_id']),
        distance: m['distance'] == null ? null : asDouble(m['distance']),
        error: m['error']?.toString(),
      );

  Map<String, Object?> toMap() => {
        'landmark_id': landmarkId,
        'landmark_title': landmarkTitle,
        'user_lat': userLat,
        'user_lon': userLon,
        'created_at': createdAt,
        'status': status,
        'job_id': jobId,
        'distance': distance,
        'error': error,
      };
}
