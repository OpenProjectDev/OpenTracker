import 'package:flutter/material.dart';

import '../models/tracker.dart';

/// A timer for a timed tracker, notes otherwise. Kept apart from
/// tracker_ref.dart so the data layer doesn't import page widgets.
IconData iconForTracker(Tracker tracker) => tracker.isTimed ? Icons.timer_outlined : Icons.notes;
