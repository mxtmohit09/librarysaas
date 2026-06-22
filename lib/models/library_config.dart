import 'package:flutter/material.dart';

class FloorPlan {
  final String id;
  final String floorName;
  final int rows;
  final int cols;
  final List<String> blockedCells;
  final List<String> cabinCells;
  final List<String> lockerCells;

  const FloorPlan({
    required this.id,
    required this.floorName,
    required this.rows,
    required this.cols,
    this.blockedCells = const [],
    this.cabinCells = const [],
    this.lockerCells = const [],
  });

  factory FloorPlan.fromJson(Map<String, dynamic> json) {
    return FloorPlan(
      id: json['id'] as String,
      floorName: json['floor_name'] as String,
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      blockedCells: (json['blocked_cells'] as List<dynamic>?)?.map((e) => e as String).toList() ?? [],
      cabinCells: (json['cabin_cells'] as List<dynamic>?)?.map((e) => e as String).toList() ?? [],
      lockerCells: (json['locker_cells'] as List<dynamic>?)?.map((e) => e as String).toList() ?? [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'floor_name': floorName,
      'rows': rows,
      'cols': cols,
      'blocked_cells': blockedCells,
      'cabin_cells': cabinCells,
      'locker_cells': lockerCells,
    };
  }

  FloorPlan copyWith({
    String? id,
    String? floorName,
    int? rows,
    int? cols,
    List<String>? blockedCells,
    List<String>? cabinCells,
    List<String>? lockerCells,
  }) {
    return FloorPlan(
      id: id ?? this.id,
      floorName: floorName ?? this.floorName,
      rows: rows ?? this.rows,
      cols: cols ?? this.cols,
      blockedCells: blockedCells ?? this.blockedCells,
      cabinCells: cabinCells ?? this.cabinCells,
      lockerCells: lockerCells ?? this.lockerCells,
    );
  }
}

/// Holds the branding & configuration for a specific library.
/// In the future, this will be fetched from Supabase via the library ID.
class LibraryConfig {
  final String id;
  final String name;
  final Color brandColor;
  final String subtitle;
  final int totalCapacity;
  final String openingHours;
  final String floor;
  final double monthlyFee;
  final double monthlyFeeCabin;
  final double monthlyFeeLocker;
  final List<FloorPlan> floors;
  final String? libraryId;
  final String? upiId;

  const LibraryConfig({
    required this.id,
    required this.name,
    required this.brandColor,
    this.subtitle = 'Study Space Management',
    this.totalCapacity = 50,
    this.openingHours = '8:00 AM – 10:00 PM',
    this.floor = 'Main Hall • 2nd Floor',
    this.monthlyFee = 1000.0,
    this.monthlyFeeCabin = 1500.0,
    this.monthlyFeeLocker = 1200.0,
    this.floors = const [],
    this.libraryId,
    this.upiId,
  });

  factory LibraryConfig.fromJson(Map<String, dynamic> json) {
    return LibraryConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      brandColor: Color(json['brand_color'] as int),
      subtitle: json['subtitle'] as String? ?? 'Study Space Management',
      totalCapacity: json['total_capacity'] as int? ?? 50,
      openingHours: json['opening_hours'] as String? ?? '8:00 AM – 10:00 PM',
      floor: json['floor'] as String? ?? 'Main Hall',
      monthlyFee: (json['monthly_fee'] as num?)?.toDouble() ?? 1000.0,
      monthlyFeeCabin: (json['monthly_fee_cabin'] as num?)?.toDouble() ?? 1500.0,
      monthlyFeeLocker: (json['monthly_fee_locker'] as num?)?.toDouble() ?? 1200.0,
      floors: (json['floors'] as List<dynamic>?)?.map((e) => FloorPlan.fromJson(e as Map<String, dynamic>)).toList() ?? [],
      libraryId: json['library_id'] as String?,
      upiId: json['upi_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'brand_color': brandColor.toARGB32(),
      'subtitle': subtitle,
      'total_capacity': totalCapacity,
      'opening_hours': openingHours,
      'floor': floor,
      'monthly_fee': monthlyFee,
      'monthly_fee_cabin': monthlyFeeCabin,
      'monthly_fee_locker': monthlyFeeLocker,
      'floors': floors.map((f) => f.toJson()).toList(),
      'library_id': libraryId,
      'upi_id': upiId,
    };
  }

  /// Default mock config — replaced when a real library is loaded
  static const LibraryConfig defaultConfig = LibraryConfig(
    id: '00000000-0000-0000-0000-000000000000',
    name: 'LIBRASpace',
    brandColor: Color(0xFFF97316),
    subtitle: 'Seat Management System',
    totalCapacity: 50,
    openingHours: '8:00 AM – 10:00 PM',
    floor: 'Main Hall • Ground Floor',
    monthlyFee: 1000.0,
    monthlyFeeCabin: 1500.0,
    monthlyFeeLocker: 1200.0,
    floors: [
      FloorPlan(
        id: 'floor_1',
        floorName: 'Ground Floor',
        rows: 8,
        cols: 10,
        blockedCells: [],
        cabinCells: [],
        lockerCells: [],
      ),
    ],
  );

  LibraryConfig copyWith({
    String? id,
    String? name,
    Color? brandColor,
    String? subtitle,
    int? totalCapacity,
    String? openingHours,
    String? floor,
    double? monthlyFee,
    double? monthlyFeeCabin,
    double? monthlyFeeLocker,
    List<FloorPlan>? floors,
    String? libraryId,
    String? upiId,
  }) {
    return LibraryConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      brandColor: brandColor ?? this.brandColor,
      subtitle: subtitle ?? this.subtitle,
      totalCapacity: totalCapacity ?? this.totalCapacity,
      openingHours: openingHours ?? this.openingHours,
      floor: floor ?? this.floor,
      monthlyFee: monthlyFee ?? this.monthlyFee,
      monthlyFeeCabin: monthlyFeeCabin ?? this.monthlyFeeCabin,
      monthlyFeeLocker: monthlyFeeLocker ?? this.monthlyFeeLocker,
      floors: floors ?? this.floors,
      libraryId: libraryId ?? this.libraryId,
      upiId: upiId ?? this.upiId,
    );
  }
}
