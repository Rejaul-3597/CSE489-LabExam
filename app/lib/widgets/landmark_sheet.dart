import 'package:flutter/material.dart';

import '../models/landmark.dart';
import '../utils/format.dart';
import 'landmark_image.dart';
import 'visit_flow.dart';

/// Details bottom sheet (used by marker taps and list taps).
/// [context] must be a context that stays alive after the sheet closes.
void showLandmarkSheet(BuildContext context, Landmark lm) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LandmarkImage(
                path: lm.image,
                width: double.infinity,
                height: 180,
                radius: 12),
            const SizedBox(height: 12),
            Text(lm.title,
                style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Score: ${formatScore(lm.score)}'),
            Text('Visits: ${lm.visitCount}'),
            Text('Average distance: ${formatDistance(lm.avgDistance)}'),
            Text(
                'Location: ${lm.lat.toStringAsFixed(4)}, ${lm.lon.toStringAsFixed(4)}'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.directions_walk),
                    label: const Text('Visit'),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      startVisit(context, lm);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Close')),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
