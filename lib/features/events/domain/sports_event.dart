import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

enum EventStatus {
  draft,
  published,
  cancelled,
  completed;

  static EventStatus fromWire(String? value) {
    return EventStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => EventStatus.published,
    );
  }
}

class SportsEvent {
  const SportsEvent({
    required this.id,
    required this.title,
    required this.sport,
    required this.description,
    required this.venueName,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.startsAt,
    required this.entryFeePaise,
    required this.capacity,
    required this.registeredCount,
    required this.pendingCount,
    required this.createdBy,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String sport;
  final String description;
  final String venueName;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime startsAt;
  final int entryFeePaise;
  final int capacity;
  final int registeredCount;
  final int pendingCount;
  final String createdBy;
  final EventStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  LatLng get latLng => LatLng(latitude, longitude);

  bool get hasEntryFee => entryFeePaise > 0;

  int get availableSpots =>
      (capacity - registeredCount - pendingCount).clamp(0, capacity).toInt();

  factory SportsEvent.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final Map<String, dynamic> data = snapshot.data() ?? <String, dynamic>{};
    final Map<String, dynamic> geo =
        (data['geo'] as Map<String, dynamic>?) ?? <String, dynamic>{};

    return SportsEvent(
      id: snapshot.id,
      title: data['title'] as String? ?? 'Untitled event',
      sport: data['sport'] as String? ?? 'Sports',
      description: data['description'] as String? ?? '',
      venueName: data['venueName'] as String? ?? 'Venue not set',
      address: data['address'] as String? ?? '',
      latitude: (geo['lat'] as num?)?.toDouble() ?? 0,
      longitude: (geo['lng'] as num?)?.toDouble() ?? 0,
      startsAt: _dateFromTimestamp(data['startsAt']) ?? DateTime.now(),
      entryFeePaise: (data['entryFeePaise'] as num?)?.toInt() ?? 0,
      capacity: (data['capacity'] as num?)?.toInt() ?? 0,
      registeredCount: (data['registeredCount'] as num?)?.toInt() ?? 0,
      pendingCount: (data['pendingCount'] as num?)?.toInt() ?? 0,
      createdBy: data['createdBy'] as String? ?? '',
      status: EventStatus.fromWire(data['status'] as String?),
      createdAt: _dateFromTimestamp(data['createdAt']),
      updatedAt: _dateFromTimestamp(data['updatedAt']),
    );
  }

  static DateTime? _dateFromTimestamp(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }
}

class CreateEventDraft {
  const CreateEventDraft({
    required this.title,
    required this.sport,
    required this.description,
    required this.venueName,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.startsAt,
    required this.entryFeePaise,
    required this.capacity,
  });

  final String title;
  final String sport;
  final String description;
  final String venueName;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime startsAt;
  final int entryFeePaise;
  final int capacity;

  Map<String, dynamic> toFirestore(String userId) {
    return <String, dynamic>{
      'title': title.trim(),
      'sport': sport.trim(),
      'description': description.trim(),
      'venueName': venueName.trim(),
      'address': address.trim(),
      'geo': <String, double>{'lat': latitude, 'lng': longitude},
      'startsAt': Timestamp.fromDate(startsAt),
      'entryFeePaise': entryFeePaise,
      'capacity': capacity,
      'registeredCount': 0,
      'pendingCount': 0,
      'createdBy': userId,
      'status': EventStatus.published.name,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
