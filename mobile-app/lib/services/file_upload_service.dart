import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:invoice_scanner/features/dashboard/screens/crop_image_screen.dart';

/// **FILE UPLOAD SERVICE**
/// Handles all file picking operations:
/// - Camera capture
/// - Gallery image selection
/// - PDF file selection
///
/// Returns File objects ready for upload to backend
class FileUploadService {
  final ImagePicker _imagePicker = ImagePicker();

  // ============================================
  // CAMERA - Take Photo
  // ============================================

  Future<File?> pickFromCamera(BuildContext context) async {
    try {
      // Check camera permission
      final status = await Permission.camera.request();

      if (!status.isGranted) {
        if (context.mounted) {
          _showPermissionDeniedDialog(context, 'Camera');
        }
        return null;
      }

      // Pick image from camera
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 85, // Compress to reduce file size
      );

      if (photo == null) return null;

      return File(photo.path);
    } catch (e) {
      if (context.mounted) {
        _showErrorSnackBar(context, 'Failed to capture image: $e');
      }
      return null;
    }
  }

  // ============================================
  // GALLERY - Pick Image
  // ============================================

  Future<File?> pickFromGallery(BuildContext context) async {
    try {
      // Request appropriate permission based on Android version
      PermissionStatus status;
      if (Platform.isAndroid) {
        // Android 13+ uses PHOTOS permission, older versions use STORAGE
        final android = await DeviceInfoPlugin().androidInfo;
        if (android.version.sdkInt >= 33) {
          status = await Permission.photos.request();
        } else {
          status = await Permission.storage.request();
        }

        // Check if permission was granted
        if (!status.isGranted) {
          if (context.mounted) {
            _showPermissionDeniedDialog(context, 'Gallery');
          }
          return null;
        }
      } else if (Platform.isIOS) {
        status = await Permission.photos.request();
        if (!status.isGranted) {
          if (context.mounted) {
            _showPermissionDeniedDialog(context, 'Gallery');
          }
          return null;
        }
      }

      debugPrint('✅ Gallery permission granted, opening picker...');

      // Pick image from gallery
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 85,
      );

      if (image == null) {
        debugPrint('Gallery cancelled by user');
        return null;
      }

      debugPrint('✅ Image selected: ${image.path}');
      return File(image.path);
    } catch (e) {
      debugPrint('❌ Gallery error: $e');
      if (context.mounted) {
        _showErrorSnackBar(context, 'Failed to pick image: $e');
      }
      return null;
    }
  }

  // ============================================
  // FILES - Pick PDF
  // ============================================

  Future<File?> pickPDF(BuildContext context) async {
    try {
      // Pick PDF file
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) return null;

      final file = result.files.first;

      // Check file size (limit to 10MB)
      if (file.size > 10 * 1024 * 1024) {
        if (context.mounted) {
          _showErrorSnackBar(context, 'File too large. Maximum size is 10MB');
        }
        return null;
      }

      return File(file.path!);
    } catch (e) {
      if (context.mounted) {
        _showErrorSnackBar(context, 'Failed to pick PDF: $e');
      }
      return null;
    }
  }

  // ============================================
  // IMAGE CROPPING
  // ============================================

  /// Crop an image using the custom crop screen
  /// Navigate to CropImageScreen and return the cropped image
  Future<File?> cropImage(
    File imageFile, {
    bool canGoBack = true,
    required BuildContext context,
  }) async {
    try {
      // Verify the file exists
      if (!await imageFile.exists()) {
        debugPrint('❌ Image file does not exist at ${imageFile.path}');
        return null;
      }

      debugPrint('🔪 Opening crop screen...');

      // Navigate to crop screen and wait for result
      final croppedFile = await Navigator.of(context).push<File?>(
        MaterialPageRoute(
          builder: (ctx) =>
              CropImageScreen(imageFile: imageFile, canGoBack: canGoBack),
        ),
      );

      if (croppedFile == null) {
        debugPrint('❌ Crop cancelled by user');
        return null;
      }

      debugPrint('✅ Image cropped successfully: ${croppedFile.path}');
      return croppedFile;
    } catch (e) {
      debugPrint('❌ Error cropping image: $e');
      return null;
    }
  }

  // ============================================
  // MULTIPLE IMAGES - Pick Multiple from Gallery
  // ============================================

  Future<List<File>> pickMultipleImages(
    BuildContext context, {
    int maxImages = 5,
  }) async {
    try {
      final List<XFile> images = await _imagePicker.pickMultiImage(
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 85,
      );

      if (images.isEmpty) return [];

      // Limit number of images
      final limitedImages = images.take(maxImages).toList();

      if (images.length > maxImages && context.mounted) {
        _showErrorSnackBar(
          context,
          'Maximum $maxImages images allowed. First $maxImages selected.',
        );
      }

      return limitedImages.map((xFile) => File(xFile.path)).toList();
    } catch (e) {
      if (context.mounted) {
        _showErrorSnackBar(context, 'Failed to pick images: $e');
      }
      return [];
    }
  }

  // ============================================
  // HELPER METHODS
  // ============================================

  void _showPermissionDeniedDialog(BuildContext context, String feature) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permission Required'),
        content: Text(
          '$feature permission is required to upload invoices. Please enable it in app settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings(); // Opens device settings
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ============================================
  // FILE INFO HELPERS
  // ============================================

  /// Get file size in human-readable format
  String getFileSize(File file) {
    final bytes = file.lengthSync();
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Get file extension
  String getFileExtension(File file) {
    return file.path.split('.').last.toUpperCase();
  }
}
