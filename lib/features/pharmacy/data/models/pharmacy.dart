import 'package:cloud_firestore/cloud_firestore.dart';

class Pharmacy {
  final String id;
  final String name;
  final String address;
  final String neighborhood;
  final String phoneNumber;
  final String whatsappNumber;
  final double latitude;
  final double longitude;
  final bool isOpen;
  final bool isOnDuty;
  final String dutySchedule;
  final DateTime? dutyStart;
  final DateTime? dutyEnd;
  final List<String> services;
  final double? distanceInMeters;
  final String country;
  final String region;

  const Pharmacy({
    required this.id,
    required this.name,
    required this.address,
    required this.neighborhood,
    required this.phoneNumber,
    this.whatsappNumber = '',
    required this.latitude,
    required this.longitude,
    this.isOpen = false,
    required this.isOnDuty,
    required this.dutySchedule,
    this.dutyStart,
    this.dutyEnd,
    this.services = const [],
    this.distanceInMeters,
    this.country = '',
    this.region = '',
  });

  String get formattedDistance {
    if (distanceInMeters == null) return '';
    if (distanceInMeters! < 1000) {
      return '${distanceInMeters!.round()} m';
    }
    return '${(distanceInMeters! / 1000).toStringAsFixed(1)} km';
  }

  bool get isCurrentlyOnDuty {
    if (!isOnDuty) return false;
    final now = DateTime.now();
    if (dutyStart != null && now.isBefore(dutyStart!)) return false;
    if (dutyEnd != null && !now.isBefore(dutyEnd!)) return false;
    return true;
  }

  factory Pharmacy.fromMap(Map<String, dynamic> map, String docId) {
    return Pharmacy(
      id: docId,
      name: map['name'] as String? ?? 'Pharmacie',
      address: map['address'] as String? ?? '',
      neighborhood: map['neighborhood'] as String? ?? '',
      phoneNumber: map['phoneNumber'] as String? ?? '',
      whatsappNumber: map['whatsappNumber'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      isOpen: map['isOpen'] as bool? ?? (map['isOnDuty'] as bool? ?? false),
      isOnDuty: map['isOnDuty'] as bool? ?? false,
      dutySchedule: map['dutySchedule'] as String? ?? '',
      dutyStart: _parseDate(map['dutyStart']),
      dutyEnd: _parseDate(map['dutyEnd']),
      services:
          (map['services'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      country: map['country'] as String? ?? '',
      region: map['region'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'address': address,
      'neighborhood': neighborhood,
      'phoneNumber': phoneNumber,
      'whatsappNumber': whatsappNumber,
      'latitude': latitude,
      'longitude': longitude,
      'isOpen': isOpen,
      'isOnDuty': isOnDuty,
      'dutySchedule': dutySchedule,
      'dutyStart': dutyStart,
      'dutyEnd': dutyEnd,
      'services': services,
      'country': country,
      'region': region,
    };
  }

  Pharmacy copyWith({double? distanceInMeters}) {
    return Pharmacy(
      id: id,
      name: name,
      address: address,
      neighborhood: neighborhood,
      phoneNumber: phoneNumber,
      whatsappNumber: whatsappNumber,
      latitude: latitude,
      longitude: longitude,
      isOpen: isOpen,
      isOnDuty: isOnDuty,
      dutySchedule: dutySchedule,
      dutyStart: dutyStart,
      dutyEnd: dutyEnd,
      services: services,
      distanceInMeters: distanceInMeters ?? this.distanceInMeters,
      country: country,
      region: region,
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
