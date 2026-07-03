import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/sports_event.dart';

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository(ref.watch(firestoreProvider));
});

final publishedEventsProvider = StreamProvider.autoDispose<List<SportsEvent>>((
  ref,
) {
  return ref.watch(eventRepositoryProvider).watchPublishedEvents();
});

class EventRepository {
  const EventRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<List<SportsEvent>> watchPublishedEvents() {
    return _firestore
        .collection('events')
        .where('status', isEqualTo: EventStatus.published.name)
        .orderBy('startsAt')
        .limit(300)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(SportsEvent.fromFirestore)
              .where((event) => event.latitude != 0 && event.longitude != 0)
              .toList(growable: false),
        );
  }

  Future<String> createEvent({
    required CreateEventDraft draft,
    required String userId,
  }) async {
    final DocumentReference<Map<String, dynamic>> ref =
        _firestore.collection('events').doc();

    await ref.set(draft.toFirestore(userId));
    return ref.id;
  }
}
