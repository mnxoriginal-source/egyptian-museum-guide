import 'package:flutter/foundation.dart';

import '../../app/localization/app_strings.dart';

String _s(Object? v) => v is String ? v : '';
double? _d(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

@immutable
class MuseumFloor {
  const MuseumFloor({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    this.sortOrder = 0,
    this.verified = false,
    this.planImageUrl,
    this.planWidthM,
    this.planHeightM,
  });

  factory MuseumFloor.fromRow(Map<String, dynamic> r) => MuseumFloor(
        id: _s(r['id']),
        nameEn: _s(r['name_en']),
        nameAr: _s(r['name_ar']),
        sortOrder: r['sort_order'] is int ? r['sort_order'] as int : 0,
        verified: r['verified'] == true,
        planImageUrl: r['plan_image_url'] as String?,
        planWidthM: _d(r['plan_width_m']),
        planHeightM: _d(r['plan_height_m']),
      );

  final String id;
  final String nameEn;
  final String nameAr;
  final int sortOrder;
  final bool verified;
  final String? planImageUrl;
  final double? planWidthM;
  final double? planHeightM;

  String name(AppStrings s) => s.pick(nameEn, nameAr);

  Map<String, dynamic> toRow() => {
        'id': id,
        'name_en': nameEn,
        'name_ar': nameAr,
        'sort_order': sortOrder,
        'verified': verified,
        'plan_image_url': planImageUrl,
        'plan_width_m': planWidthM,
        'plan_height_m': planHeightM,
      };
}

@immutable
class HallRect {
  const HallRect(this.x, this.y, this.width, this.height);
  final double x;
  final double y;
  final double width;
  final double height;
  double get centerX => x + width / 2;
  double get centerY => y + height / 2;
}

@immutable
class MuseumHall {
  const MuseumHall({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    this.floorId,
    this.descriptionEn = '',
    this.descriptionAr = '',
    this.verified = false,
    this.rect,
    this.wheelchairAccessible,
    this.qrCode,
  });

  factory MuseumHall.fromRow(Map<String, dynamic> r) {
    final x = _d(r['x_m']), y = _d(r['y_m']), w = _d(r['width_m']), h = _d(r['height_m']);
    return MuseumHall(
      id: _s(r['id']),
      floorId: r['floor_id'] as String?,
      nameEn: _s(r['name_en']),
      nameAr: _s(r['name_ar']),
      descriptionEn: _s(r['description_en']),
      descriptionAr: _s(r['description_ar']),
      verified: r['verified'] == true,
      rect: (x != null && y != null && w != null && h != null && w > 0 && h > 0) ? HallRect(x, y, w, h) : null,
      wheelchairAccessible: r['wheelchair_accessible'] as bool?,
      qrCode: r['qr_code'] as String?,
    );
  }

  final String id;
  final String? floorId;
  final String nameEn;
  final String nameAr;
  final String descriptionEn;
  final String descriptionAr;
  final bool verified;

  /// Position on the floor plan; null until imported from an official plan.
  final HallRect? rect;
  final bool? wheelchairAccessible;
  final String? qrCode;

  String name(AppStrings s) => s.pick(nameEn, nameAr);

  Map<String, dynamic> toRow() => {
        'id': id,
        'floor_id': floorId,
        'name_en': nameEn,
        'name_ar': nameAr,
        'description_en': descriptionEn,
        'description_ar': descriptionAr,
        'verified': verified,
        'x_m': rect?.x,
        'y_m': rect?.y,
        'width_m': rect?.width,
        'height_m': rect?.height,
        'wheelchair_accessible': wheelchairAccessible,
        'qr_code': qrCode,
      };
}

@immutable
class HallConnection {
  const HallConnection({
    required this.fromHallId,
    required this.toHallId,
    this.distanceM,
    this.connectionType = 'walkway',
    this.wheelchairAccessible = false,
    this.bidirectional = true,
    this.verified = false,
  });

  factory HallConnection.fromRow(Map<String, dynamic> r) => HallConnection(
        fromHallId: _s(r['from_hall_id']),
        toHallId: _s(r['to_hall_id']),
        distanceM: _d(r['distance_m']),
        connectionType: _s(r['connection_type']).isEmpty ? 'walkway' : _s(r['connection_type']),
        wheelchairAccessible: r['wheelchair_accessible'] == true,
        bidirectional: r['bidirectional'] != false,
        verified: r['verified'] == true,
      );

  final String fromHallId;
  final String toHallId;
  final double? distanceM;
  final String connectionType;
  final bool wheelchairAccessible;
  final bool bidirectional;
  final bool verified;

  Map<String, dynamic> toRow() => {
        'from_hall_id': fromHallId,
        'to_hall_id': toHallId,
        'distance_m': distanceM,
        'connection_type': connectionType,
        'wheelchair_accessible': wheelchairAccessible,
        'bidirectional': bidirectional,
        'verified': verified,
      };
}

@immutable
class MuseumMapData {
  const MuseumMapData({this.floors = const [], this.halls = const [], this.connections = const []});

  factory MuseumMapData.fromJson(Map<String, dynamic> j) => MuseumMapData(
        floors: ((j['floors'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(MuseumFloor.fromRow).toList(),
        halls: ((j['halls'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(MuseumHall.fromRow).toList(),
        connections: ((j['connections'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(HallConnection.fromRow).toList(),
      );

  final List<MuseumFloor> floors;
  final List<MuseumHall> halls;
  final List<HallConnection> connections;

  bool get isEmpty => floors.isEmpty && halls.isEmpty;

  MuseumHall? hall(String? id) {
    if (id == null) return null;
    for (final h in halls) {
      if (h.id == id) return h;
    }
    return null;
  }

  List<MuseumHall> hallsOn(String floorId) => halls.where((h) => h.floorId == floorId).toList();

  Map<String, dynamic> toJson() => {
        'floors': floors.map((f) => f.toRow()).toList(),
        'halls': halls.map((h) => h.toRow()).toList(),
        'connections': connections.map((c) => c.toRow()).toList(),
      };
}
