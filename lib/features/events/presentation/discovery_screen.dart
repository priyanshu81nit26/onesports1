import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/neon_button.dart';
import '../../auth/data/auth_repository.dart';
import '../../payments/data/payment_repository.dart';
import '../data/event_repository.dart';
import '../domain/sports_event.dart';

class DiscoveryScreen extends ConsumerStatefulWidget {
  const DiscoveryScreen({super.key});

  @override
  ConsumerState<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends ConsumerState<DiscoveryScreen> {
  final MapController _mapController = MapController();
  final Distance _distance = const Distance();
  LatLng _mapCenter = AppConstants.defaultMapCenter;
  double _radiusKm = 10;
  SportsEvent? _selectedEvent;
  String? _registeringEventId;

  List<SportsEvent> _eventsWithinRadius(List<SportsEvent> events) {
    return events
        .where((event) {
          final double distanceKm = _distance.as(
            LengthUnit.Kilometer,
            _mapCenter,
            event.latLng,
          );
          return distanceKm <= _radiusKm;
        })
        .toList(growable: false);
  }

  Future<void> _registerForEvent(SportsEvent event) async {
    setState(() => _registeringEventId = event.id);
    try {
      final PaymentLinkResult result = await ref
          .read(paymentRepositoryProvider)
          .createPaymentLink(eventId: event.id);

      if (result.isFree) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration confirmed.')),
        );
        return;
      }

      final String? checkoutUrl = result.checkoutUrl;
      if (checkoutUrl == null || checkoutUrl.isEmpty) {
        throw StateError('Missing checkout URL.');
      }

      final Uri uri = Uri.parse(checkoutUrl);
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        throw StateError('Could not open Stripe checkout.');
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Registration could not start. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _registeringEventId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<SportsEvent>> eventsState = ref.watch(
      publishedEventsProvider,
    );
    final User? user = ref.watch(firebaseAuthProvider).currentUser;

    return Scaffold(
      body: eventsState.when(
        data: (events) {
          final List<SportsEvent> nearbyEvents = _eventsWithinRadius(events);
          final List<Marker> markers = events
              .map(
                (event) => Marker(
                  point: event.latLng,
                  width: 52,
                  height: 58,
                  alignment: Alignment.topCenter,
                  child: _EventMarker(
                    event: event,
                    selected: _selectedEvent?.id == event.id,
                    onTap: () {
                      setState(() => _selectedEvent = event);
                      _mapController.move(event.latLng, 13);
                    },
                  ),
                ),
              )
              .toList(growable: false);

          return Stack(
            children: <Widget>[
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: AppConstants.defaultMapCenter,
                  initialZoom: AppConstants.defaultMapZoom,
                  minZoom: 3,
                  maxZoom: 18,
                  onPositionChanged: (camera, hasGesture) {
                    if (hasGesture) {
                      setState(() => _mapCenter = camera.center);
                    }
                  },
                ),
                children: <Widget>[
                  TileLayer(
                    urlTemplate: AppConstants.darkTileUrl,
                    subdomains: AppConstants.tileSubdomains,
                    userAgentPackageName: AppConstants.tileUserAgent,
                  ),
                  MarkerClusterLayerWidget(
                    options: MarkerClusterLayerOptions(
                      maxClusterRadius: 52,
                      size: const Size(48, 48),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(48),
                      markers: markers,
                      builder: (context, clusteredMarkers) {
                        return _ClusterBubble(count: clusteredMarkers.length);
                      },
                    ),
                  ),
                ],
              ),
              Positioned(
                left: AppSpacing.md,
                right: AppSpacing.md,
                top: 0,
                child: SafeArea(
                  bottom: false,
                  child: _DiscoveryTopBar(
                    radiusKm: _radiusKm,
                    eventCount: nearbyEvents.length,
                    onRadiusChanged: (value) {
                      setState(() => _radiusKm = value);
                    },
                    onSignOut: () => ref.read(authRepositoryProvider).signOut(),
                    userName: user?.displayName ?? 'Player',
                  ),
                ),
              ),
              Positioned(
                right: AppSpacing.md,
                bottom: 310,
                child: SafeArea(
                  top: false,
                  child: GlassContainer(
                    padding: EdgeInsets.zero,
                    radius: AppRadii.md,
                    onTap: () => context.push('/create-event'),
                    child: const SizedBox(
                      width: 56,
                      height: 56,
                      child: Icon(LucideIcons.plus, color: AppColors.neonCyan),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _NearbyEventsSheet(
                  events: nearbyEvents,
                  selectedEvent: _selectedEvent,
                  registeringEventId: _registeringEventId,
                  onSelect: (event) {
                    setState(() => _selectedEvent = event);
                    _mapController.move(event.latLng, 13);
                  },
                  onRegister: _registerForEvent,
                ),
              ),
            ],
          );
        },
        loading:
            () => const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
        error:
            (error, stackTrace) => Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    'Events could not be loaded. Check your network and Firebase rules.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ),
            ),
      ),
    );
  }
}

class _DiscoveryTopBar extends StatelessWidget {
  const _DiscoveryTopBar({
    required this.radiusKm,
    required this.eventCount,
    required this.onRadiusChanged,
    required this.onSignOut,
    required this.userName,
  });

  final double radiusKm;
  final int eventCount;
  final ValueChanged<double> onRadiusChanged;
  final VoidCallback onSignOut;
  final String userName;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      padding: const EdgeInsets.all(AppSpacing.md),
      shadows: <BoxShadow>[
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.28),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(LucideIcons.search, color: AppColors.neonCyan),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Nearby sports',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Sign out',
                onPressed: onSignOut,
                icon: const Icon(LucideIcons.log_out),
              ),
            ],
          ),
          Text(
            '$eventCount events around $userName',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              _RadiusChip(
                label: '5 km',
                selected: radiusKm == 5,
                onTap: () => onRadiusChanged(5),
              ),
              _RadiusChip(
                label: '10 km',
                selected: radiusKm == 10,
                onTap: () => onRadiusChanged(10),
              ),
              _RadiusChip(
                label: 'City',
                selected: radiusKm == AppConstants.cityRadiusKm,
                onTap: () => onRadiusChanged(AppConstants.cityRadiusKm),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RadiusChip extends StatelessWidget {
  const _RadiusChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color:
                selected
                    ? AppColors.neonCyan.withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color:
                  selected
                      ? AppColors.neonCyan
                      : Colors.white.withValues(alpha: 0.12),
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: selected ? AppColors.neonCyan : AppColors.primaryText,
            ),
          ),
        ),
      ),
    );
  }
}

class _NearbyEventsSheet extends StatelessWidget {
  const _NearbyEventsSheet({
    required this.events,
    required this.selectedEvent,
    required this.registeringEventId,
    required this.onSelect,
    required this.onRegister,
  });

  final List<SportsEvent> events;
  final SportsEvent? selectedEvent;
  final String? registeringEventId;
  final ValueChanged<SportsEvent> onSelect;
  final ValueChanged<SportsEvent> onRegister;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: GlassContainer(
        margin: const EdgeInsets.all(AppSpacing.md),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        radius: AppRadii.xl,
        opacity: 0.16,
        shadows: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.34),
            blurRadius: 32,
            offset: const Offset(0, -12),
          ),
        ],
        child: SizedBox(
          height: 250,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    'Nearby Events',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  Text(
                    '${events.length}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.neonCyan,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child:
                    events.isEmpty
                        ? const _EmptyEventsState()
                        : ListView.separated(
                          padding: EdgeInsets.zero,
                          itemCount: events.length,
                          separatorBuilder:
                              (context, index) => Divider(
                                color: Colors.white.withValues(alpha: 0.08),
                                height: 1,
                              ),
                          itemBuilder: (context, index) {
                            final SportsEvent event = events[index];
                            return _EventListItem(
                              event: event,
                              selected: selectedEvent?.id == event.id,
                              registering: registeringEventId == event.id,
                              onTap: () => onSelect(event),
                              onRegister: () => onRegister(event),
                            );
                          },
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventListItem extends StatelessWidget {
  const _EventListItem({
    required this.event,
    required this.selected,
    required this.registering,
    required this.onTap,
    required this.onRegister,
  });

  final SportsEvent event;
  final bool selected;
  final bool registering;
  final VoidCallback onTap;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    final NumberFormat currency = NumberFormat.simpleCurrency(
      locale: 'en_IN',
      name: 'INR',
    );
    final DateFormat dateFormat = DateFormat('EEE, d MMM - h:mm a');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        selected
                            ? AppColors.neonCyan.withValues(alpha: 0.18)
                            : Colors.white.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(
                      color:
                          selected
                              ? AppColors.neonCyan
                              : Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: const Icon(
                    LucideIcons.trophy,
                    size: 20,
                    color: AppColors.neonCyan,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${event.sport} - ${event.venueName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        dateFormat.format(event.startsAt),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    event.hasEntryFee
                        ? currency.format(event.entryFeePaise / 100)
                        : 'Free entry',
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: AppColors.success),
                  ),
                ),
                SizedBox(
                  width: 132,
                  child: NeonButton(
                    label: event.hasEntryFee ? 'Register' : 'Join',
                    isLoading: registering,
                    enabled: event.availableSpots > 0,
                    expanded: false,
                    onPressed: onRegister,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyEventsState extends StatelessWidget {
  const _EmptyEventsState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              LucideIcons.map_pin_off,
              color: AppColors.secondaryText,
              size: 32,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'No events in this radius yet.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Move the map, widen the radius, or create the first event.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _EventMarker extends StatelessWidget {
  const _EventMarker({
    required this.event,
    required this.selected,
    required this.onTap,
  });

  final SportsEvent event;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: event.title,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 52,
          height: 58,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: selected ? 48 : 42,
                height: selected ? 48 : 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.background.withValues(alpha: 0.92),
                  border: Border.all(
                    color: selected ? AppColors.neonCyan : AppColors.neonPurple,
                    width: selected ? 2 : 1.4,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: (selected
                              ? AppColors.neonCyan
                              : AppColors.neonPurple)
                          .withValues(alpha: 0.36),
                      blurRadius: selected ? 22 : 14,
                    ),
                  ],
                ),
                child: const Icon(
                  LucideIcons.map_pin,
                  color: AppColors.primaryText,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClusterBubble extends StatelessWidget {
  const _ClusterBubble({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.background.withValues(alpha: 0.94),
        border: Border.all(color: AppColors.neonCyan, width: 1.4),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.neonCyan.withValues(alpha: 0.36),
            blurRadius: 18,
          ),
        ],
      ),
      child: Text(
        count.toString(),
        style: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(color: AppColors.neonCyan),
      ),
    );
  }
}
