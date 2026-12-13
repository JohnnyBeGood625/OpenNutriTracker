import 'package:flutter/material.dart';

/// Colour of a day in the calendar, by the user's 0-10 rating.
({Color fill, Color text}) ratingColors(int rating) {
  const dark = Color(0xFF1A1A1A);
  if (rating <= 2) return (fill: const Color(0xFFB3261E), text: Colors.white);
  if (rating <= 4) return (fill: const Color(0xFFE8710A), text: dark);
  if (rating <= 6) return (fill: const Color(0xFFF9D23C), text: dark);
  if (rating <= 8) return (fill: const Color(0xFF7CC464), text: dark);
  return (fill: const Color(0xFF0B6E4F), text: Colors.white);
}
