import 'dart:async';

import 'package:flutter/material.dart';

import '../data/landmark_store.dart';
import '../data/location_service.dart';
import '../data/repository.dart';
import '../data/sync_service.dart';
import '../models/landmark.dart';
import '../models/visit.dart';
import '../utils/format.dart';
import 'dialogs.dart';

/// Visit button logic:
/// GPS -> save visit locally -> (try to) send -> WorkManager polls the job.
Future<void> startVisit(BuildContext context, Landmark lm) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(const SnackBar(content: Text('Getting your location...')));
  try {
    final pos = await LocationService.current();
    messenger.hideCurrentSnackBar();
    final visit =
        await Repository().recordVisit(lm, pos.latitude, pos.longitude);
    BackgroundSync.trigger(); // WorkManager takes over from here
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) =>
          VisitResultDialog(localId: visit.localId!, landmarkTitle: lm.title),
    );
  } on LocationException catch (e) {
    messenger.hideCurrentSnackBar();
    if (!context.mounted) return;
    await showErrorDialog(context, 'Location problem', e.message);
  } catch (e) {
    messenger.hideCurrentSnackBar();
    if (!context.mounted) return;
    await showErrorDialog(context, 'Visit failed', '$e');
  }
}

/// Shows the visit state. It only re-reads the LOCAL database every 2 seconds;
/// the real polling of the server is done by the WorkManager worker.
class VisitResultDialog extends StatefulWidget {
  final int localId;
  final String landmarkTitle;
  const VisitResultDialog(
      {super.key, required this.localId, required this.landmarkTitle});

  @override
  State<VisitResultDialog> createState() => _VisitResultDialogState();
}

class _VisitResultDialogState extends State<VisitResultDialog> {
  final Repository _repo = Repository();
  Timer? _timer;
  Visit? _visit;
  bool _refreshedScores = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final v = await _repo.getVisit(widget.localId);
    if (!mounted) return;
    setState(() => _visit = v);
    if (v != null && v.isResolved) {
      _timer?.cancel();
      if (v.status == Visit.done && !_refreshedScores) {
        _refreshedScores = true;
        LandmarkStore.instance.refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _visit;
    Widget icon;
    String title;
    String message;

    if (v == null) {
      icon = const CircularProgressIndicator();
      title = 'Visiting...';
      message = widget.landmarkTitle;
    } else if (v.status == Visit.done) {
      icon = const Icon(Icons.check_circle, color: Colors.green, size: 48);
      title = 'Visit successful';
      message =
          'You visited ${widget.landmarkTitle}.\nDistance: ${formatDistance(v.distance ?? 0)}';
    } else if (v.status == Visit.failed) {
      icon = const Icon(Icons.error, color: Colors.red, size: 48);
      title = 'Visit failed';
      message = v.error ?? 'Something went wrong.';
    } else if (v.status == Visit.queued) {
      icon = const Icon(Icons.cloud_off, color: Colors.orange, size: 48);
      title = 'Saved - waiting for internet';
      message =
          'You are offline. Your visit is queued and will be sent automatically when the connection is back.';
    } else {
      icon = const SizedBox(
          width: 40, height: 40, child: CircularProgressIndicator());
      title = 'Processing visit...';
      message =
          'The server is calculating the distance. This takes a few seconds. You can close this window; it keeps working in the background.';
    }

    return AlertDialog(
      title: Text(title, textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [icon, const SizedBox(height: 16), Text(message, textAlign: TextAlign.center)],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }
}
