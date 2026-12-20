import 'package:flutter/material.dart';

import '../models/visit.dart';

/// Icon and colour for each outcome, kept out of the model on purpose.
extension OutcomeStyle on Outcome {
  IconData get icon => switch (this) {
        Outcome.visited => Icons.storefront_outlined,
        Outcome.orderPlaced => Icons.shopping_bag_outlined,
        Outcome.shopClosed => Icons.door_front_door_outlined,
        Outcome.followUp => Icons.event_repeat,
      };

  Color get color => switch (this) {
        Outcome.visited => Colors.blue.shade600,
        Outcome.orderPlaced => Colors.green.shade600,
        Outcome.shopClosed => Colors.blueGrey.shade500,
        Outcome.followUp => Colors.orange.shade700,
      };
}
