import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../data/landmark_store.dart';
import '../models/landmark.dart';

Future<void> showErrorDialog(
    BuildContext context, String title, String message) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.error_outline, color: Colors.red),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
      ],
    ),
  );
}

Future<void> confirmAndDelete(BuildContext context, Landmark lm) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete landmark?'),
      content: Text('"${lm.title}" will be hidden from the list. '
          'You can restore it later from Add / View > Manage.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await LandmarkStore.instance.delete(lm);
    messenger.showSnackBar(SnackBar(
      content: Text('Deleted "${lm.title}"'),
      action: SnackBarAction(
        label: 'UNDO',
        onPressed: () async {
          try {
            await LandmarkStore.instance.restore(lm);
          } on ApiException catch (e) {
            messenger.showSnackBar(SnackBar(content: Text(e.message)));
          }
        },
      ),
    ));
  } on ApiException catch (e) {
    if (!context.mounted) return;
    await showErrorDialog(
        context,
        e.network ? 'You are offline' : 'Could not delete',
        e.network
            ? 'Landmarks can only be deleted while online. Please reconnect and try again.'
            : e.message);
  }
}

Future<void> restoreWithMessage(BuildContext context, Landmark lm) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await LandmarkStore.instance.restore(lm);
    messenger.showSnackBar(SnackBar(content: Text('Restored "${lm.title}"')));
  } on ApiException catch (e) {
    if (!context.mounted) return;
    await showErrorDialog(
        context,
        e.network ? 'You are offline' : 'Could not restore',
        e.network
            ? 'Landmarks can only be restored while online. Please reconnect and try again.'
            : e.message);
  }
}
