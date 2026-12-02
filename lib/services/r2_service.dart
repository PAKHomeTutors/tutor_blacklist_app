import 'dart:io';
import 'dart:typed_data';
import 'package:minio/minio.dart';
import 'package:minio/io.dart';

class R2Service {
  // ===========================================================================
  // 🔴 YAHAN APNI CLOUDFLARE R2 KI DETAILS DAALEIN 🔴
  // ===========================================================================
  
  // Account ID ke baad .r2.cloudflarestorage.com lagayen (bina https:// ke)
  final String _endpoint = '3b8188cfea37498da5499f10cbf46dd5.r2.cloudflarestorage.com'; 
  
  // Aapki Access Key ID
  final String _accessKey = 'c510fe15a49ae5386ef65318ae4ad7a1'; 
  
  // Aapki Secret Access Key
  final String _secretKey = '2b56325d58bafd9f7b327114454448878ee9bdf1b768ec6515b5b90101bfbe4d'; 
  
  // Aapka Bucket Name
  final String _bucketName = 'my-blacklist-data'; 
  
  // Agar aapne public domain set kiya hai to yahan dalein, warna khali chhor dein
  final String _publicBaseUrl = ''; 

  // ===========================================================================

  late final Minio _minio;

  R2Service() {
    _minio = Minio(
      endPoint: _endpoint,
      accessKey: _accessKey,
      secretKey: _secretKey,
      useSSL: true, // Cloudflare R2 ke liye SSL lazmi hai
      region: 'auto', // R2 ke liye region 'auto' hota hai
    );
  }

  /// File ko R2 par upload karta hai aur uska URL return karta hai
  Future<String> uploadFile(File file, String fileName) async {
    try {
      // File ko Uint8List (bytes) mein read karein (Fixes the Stream Error)
      final Uint8List fileBytes = await file.readAsBytes();

      // Minio mein upload karein
      await _minio.putObject(
        _bucketName,
        fileName,
        Stream.value(fileBytes),
        size: fileBytes.length,
      );

      // Upload hone ke baad URL return karein
      if (_publicBaseUrl.isNotEmpty) {
        return '$_publicBaseUrl/$fileName';
      } else {
        // Agar public URL nahi hai, to direct R2 ka path return karein
        return 'https://$_endpoint/$_bucketName/$fileName';
      }
    } catch (e) {
      print('R2 Upload Error: $e');
      throw Exception('File upload failed: $e');
    }
  }

  /// Agar aapko file delete karni ho (future use ke liye)
  Future<void> deleteFile(String fileName) async {
    try {
      await _minio.removeObject(_bucketName, fileName);
    } catch (e) {
      print('R2 Delete Error: $e');
    }
  }
}
