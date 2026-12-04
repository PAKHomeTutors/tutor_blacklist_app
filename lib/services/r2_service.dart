import 'dart:io';

import 'package:minio/minio.dart';
import 'package:path/path.dart' as p;

/// Custom exception thrown when an R2 upload fails.
///
/// Has a [userMessage] that is safe to show directly in a SnackBar.
/// Keep the raw [cause] for debug logging only.
class R2UploadException implements Exception {
  final String userMessage;
  final Object cause;

  R2UploadException(this.userMessage, this.cause);

  @override
  String toString() => 'R2UploadException: $userMessage (cause: $cause)';
}

class R2Service {
  // ---------------------------------------------------------------------------
  // 🔐 CREDENTIALS - Replace with your Cloudflare R2 values
  // ---------------------------------------------------------------------------
  static const String _endpoint = 'YOUR_ACCOUNT_ID.r2.cloudflarestorage.com';
  static const String _accessKey = 'YOUR_R2_ACCESS_KEY_ID';
  static const String _secretKey = 'YOUR_R2_SECRET_ACCESS_KEY';
  static const String _bucketName = 'YOUR_BUCKET_NAME';
  static const String _publicBaseUrl = 'https://YOUR_PUBLIC_R2_DOMAIN';

  late final Minio _minio;

  R2Service() {
    _minio = Minio(
      endPoint: _endpoint,
      accessKey: _accessKey,
      secretKey: _secretKey,
      region: 'auto', // Required for Cloudflare R2
      useSSL: true,
    );
  }

  /// Uploads a file to R2 and returns the public URL.
  ///
  /// Throws [R2UploadException] with a user-friendly message on any failure
  /// (network, credentials, bucket issues, etc.). Never leaks raw exceptions
  /// to the UI.
  Future<String> uploadFile(File file, String fileName) async {
    try {
      // Sanity check: file actually exists
      if (!await file.exists()) {
        throw R2UploadException(
          'Selected file no longer exists. Please pick it again.',
          'File not found: ${file.path}',
        );
      }

      // Ensure bucket exists
      final bucketExists = await _minio.bucketExists(_bucketName);
      if (!bucketExists) {
        await _minio.makeBucket(_bucketName);
      }

      // Content type from extension
      final ext = p.extension(file.path).toLowerCase();
      final contentType = _getContentType(ext);

      // Upload
      await _minio.fPutObject(
        _bucketName,
        fileName,
        file.path,
        contentType: contentType,
      );

      return '$_publicBaseUrl/$fileName';
    } on SocketException catch (e) {
      // No internet, DNS failure (Failed host lookup), timeout, etc.
      throw R2UploadException(
        'Failed to upload document. Please check your internet connection.',
        e,
      );
    } on R2UploadException {
      // Already wrapped
      rethrow;
    } catch (e) {
      // Anything else (S3 auth errors, bucket policy issues, etc.)
      throw R2UploadException(
        'Failed to upload document. Please try again in a moment.',
        e,
      );
    }
  }

  /// Generates a presigned URL for private bucket access (valid for 1 hour).
  Future<String> getPresignedUrl(String fileName) async {
    try {
      return await _minio.presignedGetObject(
        _bucketName,
        fileName,
        expires: 3600,
      );
    } catch (e) {
      throw R2UploadException(
        'Unable to generate document link. Please try again.',
        e,
      );
    }
  }

  String _getContentType(String extension) {
    switch (extension) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.pdf':
        return 'application/pdf';
      default:
        return 'application/octet-stream';
    }
  }
}
