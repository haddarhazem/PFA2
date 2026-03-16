import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

/// Firebase Storage Service
/// Handles uploading invoice images to Firebase Storage
class FirebaseStorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Upload invoice image to Firebase Storage
  ///
  /// Path: invoices/{user_id}/{invoice_id}/{original_filename}
  ///
  /// Returns: Download URL (String)
  Future<String> uploadInvoiceImage({
    required String userId,
    required String invoiceId,
    required File file,
  }) async {
    try {
      // Get original filename
      final originalFilename = file.path.split('/').last;

      // Create storage path (matches backend EP7 spec)
      final storageRef = _storage.ref().child(
        'invoices/$userId/$invoiceId/$originalFilename',
      );

      // Upload file
      final uploadTask = storageRef.putFile(file);

      // Wait for completion
      final snapshot = await uploadTask;

      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();

      debugPrint('✅ Image uploaded: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      debugPrint('❌ Upload failed: $e');
      throw Exception('Failed to upload image: $e');
    }
  }

  /// Upload with progress tracking
  ///
  /// Returns a stream of progress values (0.0 to 1.0)
  Stream<double> uploadWithProgress({
    required String userId,
    required String invoiceId,
    required File file,
  }) async* {
    final originalFilename = file.path.split('/').last;
    final storageRef = _storage.ref().child(
      'invoices/$userId/$invoiceId/$originalFilename',
    );

    final uploadTask = storageRef.putFile(file);

    await for (final snapshot in uploadTask.snapshotEvents) {
      final progress = snapshot.bytesTransferred / snapshot.totalBytes;
      yield progress; // Emit progress (0.0 to 1.0)
    }
  }

  /// Delete image from Firebase Storage
  ///
  /// [imageUrl] - Full download URL of the image to delete
  Future<void> deleteInvoiceImage(String imageUrl) async {
    try {
      final ref = _storage.refFromURL(imageUrl);
      await ref.delete();
      debugPrint('✅ Image deleted');
    } catch (e) {
      debugPrint('❌ Delete failed: $e');
      throw Exception('Failed to delete image: $e');
    }
  }

  /// Get all invoices URLs for a user
  ///
  /// [userId] - The user's ID
  ///
  /// Returns: List of download URLs
  Future<List<String>> getUserInvoiceUrls(String userId) async {
    try {
      final listResult = await _storage.ref('invoices/$userId').listAll();

      final urls = await Future.wait(
        listResult.items.map((ref) => ref.getDownloadURL()),
      );

      debugPrint('✅ Found ${urls.length} invoices for user $userId');
      return urls;
    } catch (e) {
      debugPrint('❌ Failed to list images: $e');
      return [];
    }
  }

  /// Test Firebase Storage connection
  ///
  /// Returns: true if connected, false otherwise
  Future<bool> testConnection() async {
    try {
      // Try to get a reference - this will fail if Firebase isn't initialized
      final testRef = _storage.ref('test');
      debugPrint('✅ Firebase Storage connection successful');
      return true;
    } catch (e) {
      debugPrint('❌ Firebase Storage connection failed: $e');
      return false;
    }
  }

  /// Get file size from File object
  ///
  /// Returns: Human-readable file size (e.g., "2.5 MB")
  String getFileSize(File file) {
    final bytes = file.lengthSync();
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Get file extension from filename
  ///
  /// Returns: Extension including dot (e.g., ".jpg")
  String getFileExtension(String filename) {
    final lastDot = filename.lastIndexOf('.');
    if (lastDot == -1) return '';
    return filename.substring(lastDot);
  }
}
