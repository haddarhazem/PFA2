import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:invoice_scanner/core/theme/app_colors.dart';

/// **CROP IMAGE SCREEN**
/// Provides a simple crop UI with touch controls and sliders
/// User can adjust crop area, zoom, and preview before cropping
class CropImageScreen extends StatefulWidget {
  final File imageFile;
  final bool canGoBack;

  const CropImageScreen({
    required this.imageFile,
    this.canGoBack = true,
    super.key,
  });

  @override
  State<CropImageScreen> createState() => _CropImageScreenState();
}

class _CropImageScreenState extends State<CropImageScreen> {
  late img.Image _originalImage;
  late Size _imageSize;
  bool _isLoading = true;

  // Crop area parameters (0-1 scale, relative to image)
  double _cropLeft = 0.1;
  double _cropTop = 0.1;
  double _cropRight = 0.9;
  double _cropBottom = 0.9;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  /// Load and decode the image
  Future<void> _loadImage() async {
    try {
      final imageBytes = await widget.imageFile.readAsBytes();
      _originalImage = img.decodeImage(imageBytes)!;
      _imageSize = Size(
        _originalImage.width.toDouble(),
        _originalImage.height.toDouble(),
      );
      setState(() => _isLoading = false);
    } catch (e) {
      debugPrint('❌ Error loading image: $e');
      if (mounted) Navigator.pop(context, null);
    }
  }

  /// Convert normalized crop coordinates to image coordinates
  Rect _getCropRect() {
    final img_width = _originalImage.width;
    final img_height = _originalImage.height;

    return Rect.fromLTRB(
      (_cropLeft * img_width).toInt().toDouble(),
      (_cropTop * img_height).toInt().toDouble(),
      (_cropRight * img_width).toInt().toDouble(),
      (_cropBottom * img_height).toInt().toDouble(),
    );
  }

  /// Perform the actual crop
  Future<void> _performCrop() async {
    try {
      final cropRect = _getCropRect();

      // Crop the image
      final croppedImage = img.copyCrop(
        _originalImage,
        x: cropRect.left.toInt(),
        y: cropRect.top.toInt(),
        width: cropRect.width.toInt(),
        height: cropRect.height.toInt(),
      );

      // Encode to PNG
      final croppedBytes = img.encodePng(croppedImage);

      // Save to temp file
      final tempDir = Directory.systemTemp;
      final originalName = widget.imageFile.uri.pathSegments.last;

      // Create a unique directory to safely use the exact original filename without conflicts
      final uniqueDir = Directory(
        '${tempDir.path}/crop_${DateTime.now().millisecondsSinceEpoch}',
      );
      await uniqueDir.create();

      final cropFile = File('${uniqueDir.path}/$originalName');
      await cropFile.writeAsBytes(croppedBytes);

      debugPrint('✅ Image cropped: ${cropFile.path}');
      if (mounted) Navigator.pop(context, cropFile);
    } catch (e) {
      debugPrint('❌ Crop error: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Crop failed: $e')));
      }
    }
  }

  /// Handle crop area dragging
  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      final delta = details.delta;
      final moveX = delta.dx / _imageSize.width;
      final moveY = delta.dy / _imageSize.height;

      _cropLeft = (_cropLeft + moveX).clamp(0.0, _cropRight - 0.1);
      _cropTop = (_cropTop + moveY).clamp(0.0, _cropBottom - 0.1);
      _cropRight = (_cropRight + moveX).clamp(_cropLeft + 0.1, 1.0);
      _cropBottom = (_cropBottom + moveY).clamp(_cropTop + 0.1, 1.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Crop Image')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Crop Image'), elevation: 0),
      body: Column(
        children: [
          // ============================================
          // IMAGE WITH CROP OVERLAY
          // ============================================
          Expanded(
            child: GestureDetector(
              onPanUpdate: _onPanUpdate,
              child: Container(
                color: Colors.black,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Image background
                    Image.file(widget.imageFile, fit: BoxFit.contain),

                    // Darken area outside crop box
                    CustomPaint(
                      painter: _CropOverlayPainter(
                        cropLeft: _cropLeft,
                        cropTop: _cropTop,
                        cropRight: _cropRight,
                        cropBottom: _cropBottom,
                      ),
                      size: Size.infinite,
                    ),

                    // Crop box handles (corners and edges)
                    _buildCropHandles(),
                  ],
                ),
              ),
            ),
          ),

          // ============================================
          // CROP AREA SLIDERS
          // ============================================
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[900],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Horizontal position slider
                Text(
                  'Position: ${(_cropLeft * 100).toStringAsFixed(0)}% - ${(_cropRight * 100).toStringAsFixed(0)}%',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        value: _cropLeft,
                        min: 0,
                        max: _cropRight - 0.1,
                        onChanged: (value) {
                          setState(() => _cropLeft = value);
                        },
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        value: _cropRight,
                        min: _cropLeft + 0.1,
                        max: 1,
                        onChanged: (value) {
                          setState(() => _cropRight = value);
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Vertical position slider
                Text(
                  'Position: ${(_cropTop * 100).toStringAsFixed(0)}% - ${(_cropBottom * 100).toStringAsFixed(0)}%',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        value: _cropTop,
                        min: 0,
                        max: _cropBottom - 0.1,
                        onChanged: (value) {
                          setState(() => _cropTop = value);
                        },
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        value: _cropBottom,
                        min: _cropTop + 0.1,
                        max: 1,
                        onChanged: (value) {
                          setState(() => _cropBottom = value);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ============================================
          // ACTION BUTTONS
          // ============================================
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (widget.canGoBack)
                  ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context, null),
                    icon: const Icon(Icons.close),
                    label: const Text('Cancel'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey[700],
                    ),
                  ),
                ElevatedButton.icon(
                  onPressed: _performCrop,
                  icon: const Icon(Icons.check),
                  label: const Text('Crop'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Build draggable crop box handles
  Widget _buildCropHandles() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;

        final left = _cropLeft * width;
        final top = _cropTop * height;
        final right = _cropRight * width;
        final bottom = _cropBottom * height;

        const handleSize = 20.0;

        return Stack(
          children: [
            // Top-left corner
            Positioned(
              left: left - handleSize / 2,
              top: top - handleSize / 2,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() {
                    _cropLeft = ((_cropLeft * width + details.delta.dx) / width)
                        .clamp(0.0, _cropRight - 0.1);
                    _cropTop = ((_cropTop * height + details.delta.dy) / height)
                        .clamp(0.0, _cropBottom - 0.1);
                  });
                },
                child: const _CropHandle(),
              ),
            ),

            // Top-right corner
            Positioned(
              left: right - handleSize / 2,
              top: top - handleSize / 2,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() {
                    _cropRight =
                        ((_cropRight * width + details.delta.dx) / width).clamp(
                          _cropLeft + 0.1,
                          1.0,
                        );
                    _cropTop = ((_cropTop * height + details.delta.dy) / height)
                        .clamp(0.0, _cropBottom - 0.1);
                  });
                },
                child: const _CropHandle(),
              ),
            ),

            // Bottom-left corner
            Positioned(
              left: left - handleSize / 2,
              top: bottom - handleSize / 2,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() {
                    _cropLeft = ((_cropLeft * width + details.delta.dx) / width)
                        .clamp(0.0, _cropRight - 0.1);
                    _cropBottom =
                        ((_cropBottom * height + details.delta.dy) / height)
                            .clamp(_cropTop + 0.1, 1.0);
                  });
                },
                child: const _CropHandle(),
              ),
            ),

            // Bottom-right corner
            Positioned(
              left: right - handleSize / 2,
              top: bottom - handleSize / 2,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() {
                    _cropRight =
                        ((_cropRight * width + details.delta.dx) / width).clamp(
                          _cropLeft + 0.1,
                          1.0,
                        );
                    _cropBottom =
                        ((_cropBottom * height + details.delta.dy) / height)
                            .clamp(_cropTop + 0.1, 1.0);
                  });
                },
                child: const _CropHandle(),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Custom painter for crop overlay (dim outside area)
class _CropOverlayPainter extends CustomPainter {
  final double cropLeft;
  final double cropTop;
  final double cropRight;
  final double cropBottom;

  _CropOverlayPainter({
    required this.cropLeft,
    required this.cropTop,
    required this.cropRight,
    required this.cropBottom,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withOpacity(0.5);

    final cropRect = Rect.fromLTRB(
      cropLeft * size.width,
      cropTop * size.height,
      cropRight * size.width,
      cropBottom * size.height,
    );

    // Draw outside crop area (dimmed)
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);

    // Clear the crop area (make it visible)
    canvas.drawRect(cropRect, Paint()..color = Colors.transparent);

    // Draw crop box border
    canvas.drawRect(
      cropRect,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );

    // Draw grid lines (optional)
    _drawGridLines(canvas, cropRect);
  }

  void _drawGridLines(Canvas canvas, Rect rect) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..strokeWidth = 1;

    final columnWidth = rect.width / 3;
    final rowHeight = rect.height / 3;

    for (int i = 1; i < 3; i++) {
      // Vertical lines
      canvas.drawLine(
        Offset(rect.left + columnWidth * i, rect.top),
        Offset(rect.left + columnWidth * i, rect.bottom),
        paint,
      );

      // Horizontal lines
      canvas.drawLine(
        Offset(rect.left, rect.top + rowHeight * i),
        Offset(rect.right, rect.top + rowHeight * i),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) {
    return oldDelegate.cropLeft != cropLeft ||
        oldDelegate.cropTop != cropTop ||
        oldDelegate.cropRight != cropRight ||
        oldDelegate.cropBottom != cropBottom;
  }
}

/// Draggable crop handle widget
class _CropHandle extends StatelessWidget {
  const _CropHandle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 4),
        ],
      ),
    );
  }
}
