import 'package:flutter/material.dart';

class AppColors {
  // Brand Identity (Expensya Style)
  static const Color primary = Color(0xFFD91A5C); // Vibrant Magenta
  static const Color primaryDark = Color(
    0xFFA01344,
  ); // Darker shade for gradients
  static const Color accent = Color(
    0xFF2E3192,
  ); // Deep Blue/Indigo for contrast

  // Backgrounds
  static const Color background = Color(0xFFF4F6F8); // The classic "SaaS Grey"
  static const Color surface = Colors.white;

  // Text Colors
  static const Color textPrimary = Color(0xFF1A1A1A); // Almost Black
  static const Color textSecondary = Color(0xFF757575); // Grey for subtitles

  // Status Colors (Crucial for Invoices)
  static const Color success = Color(0xFF00C853); // Approved/Paid
  static const Color warning = Color(0xFFFFAB00); // Pending/Processing
  static const Color error = Color(0xFFD50000); // Rejected/Overdue

  // UI Elements
  static const Color border = Color(0xFFE0E0E0); // Light dividers
}
