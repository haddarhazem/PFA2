import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class UploadOptionsSheet extends StatefulWidget {
  const UploadOptionsSheet({super.key});

  // Static helper to show the modal
  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent, // Important for the floating look
      builder: (_) => const UploadOptionsSheet(),
    );
  }

  @override
  State<UploadOptionsSheet> createState() => _UploadOptionsSheetState();
}

class _UploadOptionsSheetState extends State<UploadOptionsSheet> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    // 1. Setup the "Pop" Animation
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    // Elastic curve gives it that "bouncy" fluid feel
    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );

    _controller.forward(); // Start animation immediately
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      height: 250, // Compact height
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- Header ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Add Invoice",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.grey),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 30),

          // --- Horizontal Options with Animation ---
          ScaleTransition(
            scale: _scaleAnimation,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround, // Space them evenly
              children: [
                _buildOption(
                  context,
                  icon: Icons.camera_alt_rounded,
                  color: AppColors.primary, // Magenta
                  label: "Scan",
                  onTap: () {
                    Navigator.pop(context);
                    print("Camera Logic");
                  },
                ),
                _buildOption(
                  context,
                  icon: Icons.image_rounded,
                  color: Colors.purple,
                  label: "Gallery",
                  onTap: () {
                    Navigator.pop(context);
                    print("Gallery Logic");
                  },
                ),
                _buildOption(
                  context,
                  icon: Icons.folder_rounded,
                  color: Colors.blue,
                  label: "Files",
                  onTap: () {
                    Navigator.pop(context);
                    print("File Logic");
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Helper for the Vertical Icon + Label layout
  Widget _buildOption(BuildContext context, {required IconData icon, required Color color, required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The Big Circle Icon
          Container(
            height: 60,
            width: 60,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1), // Soft background
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 30),
          ),
          const SizedBox(height: 8),
          // The Label
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}