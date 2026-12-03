import 'dart:async';

import 'package:flutter/material.dart';

import '../data/repository.dart';
import '../data/sync_service.dart';
import '../models/visit.dart';
import '../utils/format.dart';

class ActivityTab extends StatefulWidget {
  const ActivityTab({super.key});

  @override
  State<ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends State<ActivityTab> {
  final Repository _repo = Repository();
  List<Visit> _visits = [];
  bool _loaded = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    // Only re-reads the local database. WorkManager updates it in background.
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final v = await _repo.recentVisits();
    if (!mounted) return;
    setState(() {
      _visits = v;
      _loaded = true;
    });
  }

  Future<void> _syncNow() async {
    await BackgroundSync.trigger();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sync scheduled. It runs when online.')));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final waiting = _visits
        .where((v) => v.status == Visit.queued || v.status == Visit.pending)
        .length;

    return Column(
      children: [
        if (waiting > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Material(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(8),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.sync, color: Colors.blue),
                title: Text('$waiting visit(s) waiting to sync'),
                trailing:
                    TextButton(onPressed: _syncNow, child: const Text('Sync now')),
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              await BackgroundSync.trigger();
              await _load();
            },
            child: _visits.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      Center(child: Text('No visits yet. Visit a landmark first.')),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: _visits.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) => _VisitTile(visit: _visits[i]),
                  ),
          ),
        ),
      ],
    );
  }
}

class _VisitTile extends StatelessWidget {
  final Visit visit;
  const _VisitTile({required this.visit});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color color;
    String trailing;
    switch (visit.status) {
      case Visit.done:
        icon = Icons.check_circle;
        color = Colors.green;
        trailing = formatDistance(visit.distance ?? 0);
        break;
      case Visit.failed:
        icon = Icons.error;
        color = Colors.red;
        trailing = 'Failed';
        break;
      case Visit.queued:
        icon = Icons.cloud_off;
        color = Colors.orange;
        trailing = 'Queued';
        break;
      default:
        icon = Icons.hourglass_top;
        color = Colors.blue;
        trailing = 'Processing';
    }
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(visit.landmarkTitle),
      subtitle: Text(
        visit.status == Visit.failed && visit.error != null
            ? '${formatTime(visit.createdAt)}\n${visit.error}'
            : formatTime(visit.createdAt),
      ),
      isThreeLine: visit.status == Visit.failed && visit.error != null,
      trailing: Text(trailing,
          style: TextStyle(color: color, fontWeight: FontWeight.w600)),
    );
  }
}
