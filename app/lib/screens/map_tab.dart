import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/landmark_store.dart';
import '../utils/format.dart';
import '../widgets/landmark_sheet.dart';
import '../widgets/offline_banner.dart';

class MapTab extends StatelessWidget {
  const MapTab({super.key});

  // Centre of Bangladesh
  static const LatLng _bangladesh = LatLng(23.685, 90.3563);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LandmarkStore.instance,
      builder: (context, _) {
        final store = LandmarkStore.instance;
        final scale = ScoreScale(store.landmarks.map((l) => l.score));

        final markers = store.landmarks
            .where((l) => l.lat.abs() <= 90 && l.lon.abs() <= 180)
            .map((l) => Marker(
                  point: LatLng(l.lat, l.lon),
                  width: 44,
                  height: 44,
                  alignment: Alignment.topCenter,
                  child: GestureDetector(
                    onTap: () => showLandmarkSheet(context, l),
                    child: Icon(Icons.location_on,
                        size: 44,
                        color: scale.color(l.score),
                        shadows: const [
                          Shadow(blurRadius: 4, color: Colors.black45)
                        ]),
                  ),
                ))
            .toList();

        return Stack(
          children: [
            FlutterMap(
              options: const MapOptions(
                initialCenter: _bangladesh,
                initialZoom: 6.8,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.landmarks_app',
                ),
                MarkerLayer(markers: markers),
              ],
            ),
            if (store.offline)
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: OfflineBanner(detail: store.error),
              ),
            if (store.loading && store.landmarks.isEmpty)
              const Center(child: CircularProgressIndicator()),
            Positioned(left: 8, bottom: 8, child: _Legend()),
            const Positioned(
              right: 8,
              bottom: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.white70),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text('© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 10, color: Colors.black87)),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.9),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Score',
                style: TextStyle(fontSize: 11, color: Colors.black87)),
            const SizedBox(height: 4),
            Container(
              width: 110,
              height: 10,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                gradient: LinearGradient(colors: [
                  HSVColor.fromAHSV(1, 0, 0.85, 0.8).toColor(),
                  HSVColor.fromAHSV(1, 60, 0.85, 0.8).toColor(),
                  HSVColor.fromAHSV(1, 120, 0.85, 0.8).toColor(),
                ]),
              ),
            ),
            const SizedBox(height: 2),
            const SizedBox(
              width: 110,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('low',
                      style: TextStyle(fontSize: 10, color: Colors.black87)),
                  Text('high',
                      style: TextStyle(fontSize: 10, color: Colors.black87)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
