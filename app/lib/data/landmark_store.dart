import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/landmark.dart';
import 'repository.dart';

/// Holds the landmark list for the Map, Landmarks and Add/View tabs.
class LandmarkStore extends ChangeNotifier {
  LandmarkStore._();
  static final LandmarkStore instance = LandmarkStore._();

  final Repository _repo = Repository();

  List<Landmark> landmarks = [];
  List<Landmark> trash = [];
  bool loading = false;
  bool offline = false;
  String? error;

  Future<void> init() async {
    landmarks = await _repo.cachedLandmarks(); // show saved data instantly
    trash = await _repo.trashedLandmarks();
    notifyListeners();
    await refresh();
  }

  Future<RefreshResult> refresh() async {
    loading = true;
    notifyListeners();
    final result = await _repo.refreshLandmarks();
    landmarks = await _repo.cachedLandmarks();
    trash = await _repo.trashedLandmarks();
    offline = !result.fromNetwork;
    error = result.error;
    loading = false;
    notifyListeners();
    return result;
  }

  Future<void> add({
    required String title,
    required double lat,
    required double lon,
    File? image,
  }) async {
    await _repo.addLandmark(title: title, lat: lat, lon: lon, image: image);
    await refresh();
  }

  Future<void> delete(Landmark lm) async {
    await _repo.deleteLandmark(lm);
    landmarks = await _repo.cachedLandmarks();
    trash = await _repo.trashedLandmarks();
    notifyListeners();
  }

  Future<void> restore(Landmark lm) async {
    await _repo.restoreLandmark(lm);
    await refresh();
  }
}
