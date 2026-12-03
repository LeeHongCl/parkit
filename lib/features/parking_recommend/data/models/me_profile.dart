/// GET/PUT /api/v1/me 응답의 vehicles[] 항목.
class ServerVehicle {
  final int slot;
  final String kind; // compact | normal
  final bool isEv;
  final String nickname;

  const ServerVehicle({
    required this.slot,
    required this.kind,
    required this.isEv,
    required this.nickname,
  });

  factory ServerVehicle.fromJson(Map<String, dynamic> json) => ServerVehicle(
        slot: json['slot'] as int,
        kind: json['kind'] as String,
        isEv: json['is_ev'] as bool? ?? false,
        nickname: json['nickname'] as String? ?? '',
      );
}

/// GET/PUT /api/v1/me 응답(명세 외 2026-11-28 업데이트 — 로그인 사용자 전용).
class MeProfile {
  final String uid;
  final String? email;
  final List<ServerVehicle> vehicles;
  final int? activeSlot;

  const MeProfile({
    required this.uid,
    required this.email,
    required this.vehicles,
    required this.activeSlot,
  });

  factory MeProfile.fromJson(Map<String, dynamic> json) => MeProfile(
        uid: json['uid'] as String,
        email: json['email'] as String?,
        vehicles: ((json['vehicles'] as List?) ?? const [])
            .map((e) => ServerVehicle.fromJson(e as Map<String, dynamic>))
            .toList(),
        activeSlot: json['active_slot'] as int?,
      );
}
