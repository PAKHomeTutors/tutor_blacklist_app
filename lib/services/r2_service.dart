import 'dart:io';
import 'dart:typed_data';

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
  // 🔐 CLOUDFLARE R2 CREDENTIALS
  // ---------------------------------------------------------------------------
  static const String _endpoint = '3b8188cfea37498da5499f10cbf46dd5.r2.cloudflarestorage.com';
  static const String _accessKey = 'c510fe15a49ae5386ef65318ae4ad7a1';
  static const String _secretKey = '2b56325d58bafd9f7b327114454448878ee9bdf1b768ec6515b5b90101bfbe4d';
  static const String _bucketName = 'my-blacklist-data';
  static const String _publicBaseUrl = ''; // Empty if using direct R2 path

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
  Future<String> uploadFile(File file, String fileName) async {
    try {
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

      // Read file as bytes (Fixes the Stream Type Error)
      final Uint8List fileBytes = await file.readAsBytes();

      // Upload using putObject (fPutObject causes errors in some minio versions)
      await _minio.putObject(
        _bucketName,
        fileName,
        Stream.value(fileBytes),
        size: fileBytes.length,
      );

      if (_publicBaseUrl.isNotEmpty) {
        return '$_publicBaseUrl/$fileName';
      } else {
        return 'https://$_endpoint/$_bucketName/$fileName';
      }
    } on SocketException catch (e) {
      // No internet, DNS failure (Failed host lookup), timeout, etc.
      throw R2UploadException(
        'Failed to upload document. Please check your internet connection.',
        e,
      );
    } on R2UploadException {
      rethrow;
    } catch (e) {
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
}
