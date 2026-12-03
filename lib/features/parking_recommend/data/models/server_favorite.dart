/// GET /api/v1/me/favorites 응답 항목(명세 외 2026-11-28 업데이트).
class ServerFavorite {
  final int lotId;
  final String? name;
  final double? lat;
  final double? lng;

  const ServerFavorite({
    required this.lotId,
    required this.name,
    required this.lat,
    required this.lng,
  });

  factory ServerFavorite.fromJson(Map<String, dynamic> json) => ServerFavorite(
        lotId: json['lot_id'] as int,
        name: json['name'] as String?,
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
      );
}
