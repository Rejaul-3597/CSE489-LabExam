import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import '../data/landmark_store.dart';
import '../data/sync_service.dart';
import 'activity_tab.dart';
import 'add_tab.dart';
import 'landmarks_tab.dart';
import 'map_tab.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _titles = ['Map', 'Landmarks', 'Activity', 'Add / View'];

  int _index = 0;
  final Set<int> _opened = {0}; // tabs are built the first time they are opened
  StreamSubscription<dynamic>? _connSub;

  @override
  void initState() {
    super.initState();
    LandmarkStore.instance.init();
    BackgroundSync.trigger(); // finish anything left from the last run

    // When the internet comes back: sync queued visits + refresh the list.
    _connSub = Connectivity().onConnectivityChanged.listen((dynamic result) {
      final List<dynamic> list = result is List ? result : [result];
      final online = list.any((r) => r != ConnectivityResult.none);
      if (online) {
        BackgroundSync.trigger();
        LandmarkStore.instance.refresh();
      }
    });
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }

  Widget _tab(int i) {
    if (!_opened.contains(i)) return const SizedBox.shrink();
    switch (i) {
      case 0:
        return const MapTab();
      case 1:
        return const LandmarksTab();
      case 2:
        return const ActivityTab();
      default:
        return const AddTab();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),
      body: IndexedStack(
        index: _index,
        children: List.generate(4, _tab),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          _index = i;
          _opened.add(i);
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Map'),
          NavigationDestination(icon: Icon(Icons.list_alt_outlined), selectedIcon: Icon(Icons.list_alt), label: 'Landmarks'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Activity'),
          NavigationDestination(icon: Icon(Icons.add_location_alt_outlined), selectedIcon: Icon(Icons.add_location_alt), label: 'Add/View'),
        ],
      ),
    );
  }
}
