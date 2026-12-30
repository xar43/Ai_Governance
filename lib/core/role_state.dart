import 'package:flutter/material.dart';

// Global state for easy testing without complex backend logic yet.
// Set to false for Citizen view, true for Officer view.
final ValueNotifier<bool> isOfficerMode = ValueNotifier<bool>(false);
