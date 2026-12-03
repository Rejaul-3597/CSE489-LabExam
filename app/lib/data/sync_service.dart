import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../models/visit.dart';
import 'api_client.dart';
import 'repository.dart';

const String syncTaskName = 'syncVisits';
const String _oneOffName = 'visit-sync';
const String _periodicName = 'visit-sync-periodic';

/// The ONE background mechanism (WorkManager) that does both jobs:
///  1. sends visits that were queued while offline
///  2. polls get_job_status for pending visits until they are done/failed
class SyncService {
  final Repository _repo = Repository();

  /// Returns true when nothing is left to do (otherwise WorkManager retries
  /// later with exponential backoff).
  Future<bool> run() async {
    var networkDown = false;

    // 1) Drain the offline queue (oldest first).
    final queued = await _repo.visitsWithStatus(Visit.queued);
    for (final v in queued) {
      try {
        final jobId = await _repo.sendVisit(v);
        await _repo.updateVisit(
            v.localId!, {'status': Visit.pending, 'job_id': jobId});
      } on ApiException catch (e) {
        if (e.retryable) {
          networkDown = true;
          break;
        }
        await _repo.updateVisit(
            v.localId!, {'status': Visit.failed, 'error': e.message});
      }
    }

    // 2) Poll the pending jobs. The server needs a few seconds, so poll a
    //    few rounds here; anything still pending is retried by WorkManager.
    if (!networkDown) {
      for (var round = 0; round < 8; round++) {
        final pending = await _repo.visitsWithStatus(Visit.pending);
        if (pending.isEmpty) break;
        for (final v in pending) {
          if (v.jobId == null) continue;
          try {
            final st = await _repo.jobStatus(v.jobId!);
            if (st.status == 'done') {
              await _repo.updateVisit(v.localId!, {
                'status': Visit.done,
                'distance': st.distance ?? 0.0,
                'error': null,
              });
            } else if (st.status == 'failed') {
              await _repo.updateVisit(v.localId!, {
                'status': Visit.failed,
                'error': st.error ?? 'The server could not process this visit.',
              });
            }
          } on ApiException catch (e) {
            if (e.statusCode == 404) {
              await _repo.updateVisit(v.localId!, {
                'status': Visit.failed,
                'error': 'Visit job was not found on the server.',
              });
            } else if (e.retryable) {
              networkDown = true;
              break;
            }
          }
        }
        if (networkDown) break;
        final stillPending = await _repo.visitsWithStatus(Visit.pending);
        if (stillPending.isEmpty) break;
        await Future.delayed(const Duration(seconds: 3));
      }
    }

    // Scores change after a visit, so refresh the cached landmarks (best effort).
    await _repo.refreshLandmarks();

    return (await _repo.unresolvedVisitCount()) == 0;
  }
}

/// Entry point that WorkManager starts in a background isolate.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      return await SyncService().run(); // false => retry with backoff
    } catch (_) {
      return false;
    }
  });
}

class BackgroundSync {
  static final _constraints = Constraints(networkType: NetworkType.connected);

  static Future<void> init() async {
    try {
      await Workmanager().initialize(callbackDispatcher);
      // Safety net: also check every 15 minutes while online.
      await Workmanager().registerPeriodicTask(
        _periodicName,
        syncTaskName,
        frequency: const Duration(minutes: 15),
        constraints: _constraints,
      );
    } catch (e) {
      debugPrint('WorkManager init failed: $e');
    }
  }

  /// Ask WorkManager to run the sync as soon as the network is available.
  static Future<void> trigger() async {
    try {
      await Workmanager().registerOneOffTask(
        _oneOffName,
        syncTaskName,
        existingWorkPolicy: ExistingWorkPolicy.keep,
        constraints: _constraints,
        backoffPolicy: BackoffPolicy.exponential,
        backoffPolicyDelay: const Duration(seconds: 15),
      );
    } catch (e) {
      debugPrint('WorkManager trigger failed: $e');
    }
  }
}
