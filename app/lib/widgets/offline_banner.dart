import 'package:flutter/material.dart';

class OfflineBanner extends StatelessWidget {
  final String? detail;
  const OfflineBanner({super.key, this.detail});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.orange.shade100,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.cloud_off, size: 18, color: Colors.deepOrange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                detail == null
                    ? 'Offline - showing saved data'
                    : 'Offline - showing saved data ($detail)',
                style: const TextStyle(color: Colors.black87, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
