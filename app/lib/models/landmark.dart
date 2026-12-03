import '../utils/num_utils.dart';

class Landmark {
  final int id;
  final String title;
  final double lat;
  final double lon;
  final String image;
  final int visitCount;
  final double avgDistance;
  final double score;

  const Landmark({
    required this.id,
    required this.title,
    required this.lat,
    required this.lon,
    required this.image,
    required this.visitCount,
    required this.avgDistance,
    required this.score,
  });

  factory Landmark.fromJson(Map<String, dynamic> j) {
    final id = asInt(j['id']);
    if (id <= 0) throw const FormatException('landmark without id');
    return Landmark(
      id: id,
      title: (j['title'] ?? 'Untitled').toString(),
      lat: asDouble(j['lat']),
      lon: asDouble(j['lon']),
      image: (j['image'] ?? '').toString(),
      visitCount: asInt(j['visit_count']),
      avgDistance: asDouble(j['avg_distance']),
      score: asDouble(j['score']),
    );
  }

  factory Landmark.fromMap(Map<String, Object?> m) => Landmark(
        id: asInt(m['id']),
        title: (m['title'] ?? '').toString(),
        lat: asDouble(m['lat']),
        lon: asDouble(m['lon']),
        image: (m['image'] ?? '').toString(),
        visitCount: asInt(m['visit_count']),
        avgDistance: asDouble(m['avg_distance']),
        score: asDouble(m['score']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'lat': lat,
        'lon': lon,
        'image': image,
        'visit_count': visitCount,
        'avg_distance': avgDistance,
        'score': score,
      };
}
