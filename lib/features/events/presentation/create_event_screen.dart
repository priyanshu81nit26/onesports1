import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/glass_text_field.dart';
import '../../../core/widgets/neon_button.dart';
import '../../auth/data/auth_repository.dart';
import '../data/event_repository.dart';
import '../domain/sports_event.dart';

class CreateEventScreen extends ConsumerStatefulWidget {
  const CreateEventScreen({super.key});

  @override
  ConsumerState<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends ConsumerState<CreateEventScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _sportController = TextEditingController();
  final TextEditingController _venueController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _latitudeController = TextEditingController();
  final TextEditingController _longitudeController = TextEditingController();
  final TextEditingController _entryFeeController = TextEditingController();
  final TextEditingController _capacityController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  DateTime? _startsAt;
  bool _publishing = false;

  @override
  void dispose() {
    _titleController.dispose();
    _sportController.dispose();
    _venueController.dispose();
    _addressController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    _entryFeeController.dispose();
    _capacityController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final DateTime now = DateTime.now();
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: _startsAt ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );

    if (date == null || !mounted) {
      return;
    }

    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _startsAt ?? now.add(const Duration(hours: 2)),
      ),
    );

    if (time == null) {
      return;
    }

    setState(() {
      _startsAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _publish() async {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    if (_startsAt == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose event date and time.')),
      );
      return;
    }

    final User? user = ref.read(firebaseAuthProvider).currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in again to publish this event.')),
      );
      return;
    }

    setState(() => _publishing = true);
    try {
      final CreateEventDraft draft = CreateEventDraft(
        title: _titleController.text,
        sport: _sportController.text,
        description: _descriptionController.text,
        venueName: _venueController.text,
        address: _addressController.text,
        latitude: double.parse(_latitudeController.text.trim()),
        longitude: double.parse(_longitudeController.text.trim()),
        startsAt: _startsAt!,
        entryFeePaise:
            ((double.tryParse(_entryFeeController.text.trim()) ?? 0) * 100)
                .round(),
        capacity: int.parse(_capacityController.text.trim()),
      );

      await ref
          .read(eventRepositoryProvider)
          .createEvent(draft: draft, userId: user.uid);

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Event published.')));
      context.pop();
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Event could not be published. Check the details.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _publishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String dateLabel =
        _startsAt == null
            ? 'Choose date and time'
            : DateFormat('EEE, d MMM yyyy - h:mm a').format(_startsAt!);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.primaryText,
        title: const Text('Create Event'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            120,
          ),
          children: <Widget>[
            GlassContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Event Basics',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GlassTextField(
                    controller: _titleController,
                    label: 'Title',
                    hint: 'Sunday Box Cricket Tournament',
                    prefixIcon: LucideIcons.trophy,
                    textInputAction: TextInputAction.next,
                    validator: _requiredMin('Enter a title.', 3),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GlassTextField(
                    controller: _sportController,
                    label: 'Sport',
                    hint: 'Cricket, football, badminton',
                    prefixIcon: LucideIcons.dumbbell,
                    textInputAction: TextInputAction.next,
                    validator: _requiredMin('Enter the sport.', 2),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  InkWell(
                    onTap: _pickDateTime,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Date and time',
                        prefixIcon: Icon(LucideIcons.calendar_clock),
                      ),
                      child: Text(dateLabel),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            GlassContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Location',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GlassTextField(
                    controller: _venueController,
                    label: 'Venue',
                    hint: 'Sunny Ground',
                    prefixIcon: LucideIcons.map_pinned,
                    textInputAction: TextInputAction.next,
                    validator: _requiredMin('Enter the venue.', 2),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GlassTextField(
                    controller: _addressController,
                    label: 'Address',
                    hint: 'Area, city, state',
                    prefixIcon: LucideIcons.navigation,
                    textInputAction: TextInputAction.next,
                    validator: _requiredMin('Enter the address.', 4),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: GlassTextField(
                          controller: _latitudeController,
                          label: 'Latitude',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          validator: _latitudeValidator,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: GlassTextField(
                          controller: _longitudeController,
                          label: 'Longitude',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          validator: _longitudeValidator,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            GlassContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Registration',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: GlassTextField(
                          controller: _entryFeeController,
                          label: 'Entry fee INR',
                          hint: '0',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: _moneyValidator,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: GlassTextField(
                          controller: _capacityController,
                          label: 'Capacity',
                          hint: '16',
                          keyboardType: TextInputType.number,
                          validator: _positiveIntValidator,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GlassTextField(
                    controller: _descriptionController,
                    label: 'Description and rules',
                    hint: 'Format, rules, prizes, what to bring',
                    prefixIcon: LucideIcons.file_text,
                    maxLines: 5,
                    validator: _requiredMin('Describe the event.', 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: NeonButton(
            label: 'Publish Event',
            icon: LucideIcons.send,
            isLoading: _publishing,
            onPressed: _publish,
          ),
        ),
      ),
    );
  }

  String? Function(String?) _requiredMin(String message, int minLength) {
    return (value) {
      if (value == null || value.trim().length < minLength) {
        return message;
      }
      return null;
    };
  }

  String? _latitudeValidator(String? value) {
    final double? parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < -90 || parsed > 90) {
      return 'Invalid latitude.';
    }
    return null;
  }

  String? _longitudeValidator(String? value) {
    final double? parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < -180 || parsed > 180) {
      return 'Invalid longitude.';
    }
    return null;
  }

  String? _moneyValidator(String? value) {
    final double? parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 0) {
      return 'Invalid fee.';
    }
    return null;
  }

  String? _positiveIntValidator(String? value) {
    final int? parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed <= 0) {
      return 'Invalid capacity.';
    }
    return null;
  }
}
