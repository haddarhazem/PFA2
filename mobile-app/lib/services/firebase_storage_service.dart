import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

/// **FIREBASE STORAGE SERVICE**
/// Handles uploading invoice images to Firebase Storage
/// Returns download URLs for backend API
class FirebaseStorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Upload invoice image to Firebase Storage
  ///
  /// [userId] - User's ID (from auth)
  /// [invoiceId] - Unique invoice ID
  /// [file] - Image file to upload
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

      // Create storage path: invoices/{user_id}/{invoice_id}/{original_filename}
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

  /// Get all invoices for a user
  Future<List<String>> getUserInvoiceUrls(String userId) async {
    try {
      final listResult = await _storage.ref('invoices/$userId').listAll();

      final urls = await Future.wait(
        listResult.items.map((ref) => ref.getDownloadURL()),
      );

      return urls;
    } catch (e) {
      debugPrint('❌ Failed to list images: $e');
      return [];
    }
  }
}
