import 'dart:io';

import 'package:sqflite/sqflite.dart';

import '../models/landmark.dart';
import '../models/visit.dart';
import 'api_client.dart';
import 'app_database.dart';

class RefreshResult {
  final bool fromNetwork;
  final String? error;
  const RefreshResult(this.fromNetwork, [this.error]);
}

/// Repository: UI and workers talk to this, never to the API directly.
/// Room-style idea: the local database is the source of truth.
class Repository {
  final ApiClient _api = ApiClient();

  // ---------------- landmarks ----------------

  Future<List<Landmark>> cachedLandmarks() async {
    final db = await AppDatabase.get();
    final rows = await db.query('landmarks');
    return rows.map(Landmark.fromMap).toList();
  }

  Future<List<Landmark>> trashedLandmarks() async {
    final db = await AppDatabase.get();
    final rows = await db.query('trash');
    return rows.map(Landmark.fromMap).toList();
  }

  /// Download the list and replace the cache. On failure the old cache stays.
  Future<RefreshResult> refreshLandmarks() async {
    try {
      final fresh = await _api.getLandmarks();
      final db = await AppDatabase.get();
      await db.transaction((txn) async {
        final b = txn.batch();
        b.delete('landmarks');
        for (final l in fresh) {
          b.insert('landmarks', l.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace);
          b.delete('trash', where: 'id = ?', whereArgs: [l.id]);
        }
        await b.commit(noResult: true);
      });
      return const RefreshResult(true);
    } on ApiException catch (e) {
      return RefreshResult(false, e.message);
    } catch (e) {
      return RefreshResult(false, 'Something went wrong: $e');
    }
  }

  Future<int> addLandmark({
    required String title,
    required double lat,
    required double lon,
    File? image,
  }) =>
      _api.createLandmark(title: title, lat: lat, lon: lon, image: image);

  Future<void> deleteLandmark(Landmark lm) async {
    await _api.deleteLandmark(lm.id);
    final db = await AppDatabase.get();
    await db.insert('trash', lm.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    await db.delete('landmarks', where: 'id = ?', whereArgs: [lm.id]);
  }

  Future<void> restoreLandmark(Landmark lm) async {
    await _api.restoreLandmark(lm.id);
    final db = await AppDatabase.get();
    await db.delete('trash', where: 'id = ?', whereArgs: [lm.id]);
    await db.insert('landmarks', lm.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------- visits ----------------

  Future<List<Visit>> recentVisits({int limit = 100}) async {
    final db = await AppDatabase.get();
    final rows = await db.query('visits',
        orderBy: 'created_at DESC, local_id DESC', limit: limit);
    return rows.map(Visit.fromMap).toList();
  }

  Future<Visit?> getVisit(int localId) async {
    final db = await AppDatabase.get();
    final rows =
        await db.query('visits', where: 'local_id = ?', whereArgs: [localId]);
    return rows.isEmpty ? null : Visit.fromMap(rows.first);
  }

  Future<List<Visit>> visitsWithStatus(String status) async {
    final db = await AppDatabase.get();
    final rows = await db.query('visits',
        where: 'status = ?', whereArgs: [status], orderBy: 'created_at ASC');
    return rows.map(Visit.fromMap).toList();
  }

  Future<void> updateVisit(int localId, Map<String, Object?> values) async {
    final db = await AppDatabase.get();
    await db.update('visits', values,
        where: 'local_id = ?', whereArgs: [localId]);
  }

  Future<int> unresolvedVisitCount() async {
    final db = await AppDatabase.get();
    final r = await db.rawQuery(
        "SELECT COUNT(*) AS c FROM visits WHERE status IN ('queued','pending')");
    return Sqflite.firstIntValue(r) ?? 0;
  }

  /// 1) save the visit locally (always works, even offline)
  /// 2) try to send it right now; if offline it stays "queued" and the
  ///    WorkManager worker sends it later.
  Future<Visit> recordVisit(Landmark lm, double lat, double lon) async {
    final db = await AppDatabase.get();
    final localId = await db.insert(
        'visits',
        Visit(
          landmarkId: lm.id,
          landmarkTitle: lm.title,
          userLat: lat,
          userLon: lon,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          status: Visit.queued,
        ).toMap());
    try {
      final jobId = await _api.visitLandmark(lm.id, lat, lon);
      await updateVisit(localId, {'status': Visit.pending, 'job_id': jobId});
    } on ApiException catch (e) {
      if (!e.retryable) {
        await updateVisit(
            localId, {'status': Visit.failed, 'error': e.message});
      }
    }
    return (await getVisit(localId))!;
  }

  // Used by the background worker.
  Future<int> sendVisit(Visit v) =>
      _api.visitLandmark(v.landmarkId, v.userLat, v.userLon);

  Future<JobStatus> jobStatus(int jobId) => _api.getJobStatus(jobId);
}
