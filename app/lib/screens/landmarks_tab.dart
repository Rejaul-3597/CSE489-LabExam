import 'package:flutter/material.dart';

import '../data/landmark_store.dart';
import '../models/landmark.dart';
import '../utils/format.dart';
import '../widgets/dialogs.dart';
import '../widgets/landmark_image.dart';
import '../widgets/landmark_sheet.dart';
import '../widgets/offline_banner.dart';
import '../widgets/visit_flow.dart';

class LandmarksTab extends StatefulWidget {
  const LandmarksTab({super.key});

  @override
  State<LandmarksTab> createState() => _LandmarksTabState();
}

class _LandmarksTabState extends State<LandmarksTab> {
  final TextEditingController _minCtrl = TextEditingController();
  bool _highFirst = true;
  double? _minScore;

  @override
  void dispose() {
    _minCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final result = await LandmarkStore.instance.refresh();
    if (!mounted) return;
    if (!result.fromNetwork) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(result.error ?? 'Could not refresh. Showing saved data.')));
    }
  }

  List<Landmark> _visibleList(List<Landmark> all) {
    final list = all.where((l) => _minScore == null || l.score >= _minScore!).toList();
    list.sort((a, b) =>
        _highFirst ? b.score.compareTo(a.score) : a.score.compareTo(b.score));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LandmarkStore.instance,
      builder: (context, _) {
        final store = LandmarkStore.instance;
        final items = _visibleList(store.landmarks);

        return Column(
          children: [
            if (store.offline)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: OfflineBanner(detail: store.error),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  DropdownButton<bool>(
                    value: _highFirst,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(
                          value: true, child: Text('Score: high to low')),
                      DropdownMenuItem(
                          value: false, child: Text('Score: low to high')),
                    ],
                    onChanged: (v) => setState(() => _highFirst = v ?? true),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _minCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                          signed: true, decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Minimum score',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) =>
                          setState(() => _minScore = double.tryParse(v.trim())),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Showing ${items.length} of ${store.landmarks.length}',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
            Expanded(child: _buildList(context, store, items)),
          ],
        );
      },
    );
  }

  Widget _buildList(
      BuildContext context, LandmarkStore store, List<Landmark> items) {
    if (store.loading && store.landmarks.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (store.landmarks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(store.error ?? 'No landmarks found.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _refresh, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                Center(child: Text('No landmarks match this filter.')),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final lm = items[i];
                return Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: ListTile(
                    leading: LandmarkImage(
                        path: lm.image, width: 56, height: 56),
                    title: Text(lm.title),
                    subtitle: Text(
                        'Score: ${formatScore(lm.score)}  |  Visits: ${lm.visitCount}'),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'visit') startVisit(context, lm);
                        if (v == 'delete') confirmAndDelete(context, lm);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'visit', child: Text('Visit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                    onTap: () => showLandmarkSheet(context, lm),
                  ),
                );
              },
            ),
    );
  }
}
