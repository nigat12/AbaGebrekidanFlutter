import 'package:flutter/material.dart';

/// Tabs available in the Library screen. Defined here (rather than in the
/// screen widget) so other screens can deep-link into a specific tab.
enum LibraryTab { favourites, history, continueListening }
