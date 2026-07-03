import 'package:flutter_test/flutter_test.dart';
import 'package:onesports/features/events/domain/sports_event.dart';

void main() {
  group('SportsEvent', () {
    test('availableSpots subtracts paid and pending registrations', () {
      final SportsEvent event = _event(
        capacity: 16,
        registeredCount: 7,
        pendingCount: 3,
      );

      expect(event.availableSpots, 6);
    });

    test('availableSpots does not go below zero', () {
      final SportsEvent event = _event(
        capacity: 8,
        registeredCount: 8,
        pendingCount: 4,
      );

      expect(event.availableSpots, 0);
    });
  });
}

SportsEvent _event({
  required int capacity,
  required int registeredCount,
  required int pendingCount,
}) {
  return SportsEvent(
    id: 'event_1',
    title: 'Box Cricket',
    sport: 'Cricket',
    description: 'Local knockout tournament.',
    venueName: 'City Ground',
    address: 'Main Road',
    latitude: 20.5937,
    longitude: 78.9629,
    startsAt: DateTime(2026, 7, 10, 9),
    entryFeePaise: 50000,
    capacity: capacity,
    registeredCount: registeredCount,
    pendingCount: pendingCount,
    createdBy: 'user_1',
    status: EventStatus.published,
    createdAt: DateTime(2026, 7, 1),
    updatedAt: DateTime(2026, 7, 1),
  );
}
