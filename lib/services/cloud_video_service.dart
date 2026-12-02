import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// Thrown when a video exceeds the Spark Firestore inline limit (~700 KB)
/// and neither Firebase Storage nor a browser-compatible cloud video host is configured.
class CloudVideoSetupRequiredException implements Exception {
  final double sizeMb;
  final String message;

  CloudVideoSetupRequiredException(this.sizeMb, this.message);

  @override
  String toString() => message;
}

/// Free Cloud Video Service for EthioConnect (zero billing card required).
///
/// Tier 1 (Web + Mobile + Desktop): Cloudinary unsigned upload preset
///   - Free tier: 25 GB bandwidth/month, up to 100 MB per video, CORS enabled, permanent HTTPS CDN.
///   - Configured either in constants below, in-app setup dialog, or Firestore `settings/media_hosting`.
///
/// Tier 2 (Android / iOS / Desktop): Catbox.moe anonymous upload
///   - Zero API key required, permanent HTTPS MP4 links up to 200 MB (plays on both Mobile and Web).
class CloudVideoService {
  // Optional: Paste your free Cloudinary Cloud Name & Unsigned Upload Preset here
  // (cloudinary.com free signup -> Settings -> Upload -> Upload presets -> Add unsigned preset).
  static String cloudinaryCloudName = '';
  static String cloudinaryUploadPreset = '';

  static const int maxCloudinaryBytes = 100 * 1024 * 1024; // 100 MB
  static const int maxCatboxBytes = 200 * 1024 * 1024; // 200 MB
  static const int maxSparkInlineBytes = 700 * 1024; // 700 KB

  static bool get hasCloudinaryConfig =>
      cloudinaryCloudName.trim().isNotEmpty &&
      cloudinaryUploadPreset.trim().isNotEmpty;

  /// Load shared Cloudinary config from Firestore `settings/media_hosting` if not hardcoded.
  static Future<void> loadRemoteConfig() async {
    if (hasCloudinaryConfig || Firebase.apps.isEmpty) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('settings')
          .doc('media_hosting')
          .get()
          .timeout(const Duration(seconds: 4));
      if (!doc.exists) return;
      final data = doc.data();
      if (data == null) return;
      final cloud = (data['cloudinaryCloudName'] ?? '').toString().trim();
      final preset = (data['cloudinaryUploadPreset'] ?? '').toString().trim();
      if (cloud.isNotEmpty && preset.isNotEmpty) {
        cloudinaryCloudName = cloud;
        cloudinaryUploadPreset = preset;
      }
    } catch (e) {
      debugPrint('CloudVideoService loadRemoteConfig notice: $e');
    }
  }

  /// Save Cloudinary unsigned upload settings in memory and optionally to Firestore (admins).
  static Future<void> saveConfig({
    required String cloudName,
    required String uploadPreset,
    bool persistToFirestore = false,
  }) async {
    cloudinaryCloudName = cloudName.trim();
    cloudinaryUploadPreset = uploadPreset.trim();

    if (persistToFirestore && Firebase.apps.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('settings')
          .doc('media_hosting')
          .set({
        'cloudinaryCloudName': cloudinaryCloudName,
        'cloudinaryUploadPreset': cloudinaryUploadPreset,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  /// Ensure Cloudinary video URL enforces HTTPS and compatible MP4 playback where applicable.
  static String normalizeCloudinaryUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://')) {
      return 'https://${trimmed.substring(7)}';
    }
    return trimmed;
  }

  /// Determine the safe MIME subtype / filename extension for multipart uploads.
  static String sanitizeVideoFilename(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return 'campus_reel.mp4';
    final lower = trimmed.toLowerCase();
    if (lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.m4v')) {
      return trimmed;
    }
    return '$trimmed.mp4';
  }

  /// Upload a video file to free cloud hosting (Cloudinary or Catbox on non-Web).
  /// Returns a public HTTPS video URL, or `null` if no host could accept it here.
  static Future<String?> uploadVideo(XFile file) async {
    await loadRemoteConfig();
    final fileSize = await file.length();
    final filename = sanitizeVideoFilename(file.name);

    // 1. Cloudinary unsigned video upload (works on Web Chrome, Android, iOS, Desktop)
    if (hasCloudinaryConfig) {
      if (fileSize > maxCloudinaryBytes) {
        throw Exception(
          'Video is ${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB. '
          'Cloudinary free plan supports videos up to 100 MB.',
        );
      }

      final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/${cloudinaryCloudName.trim()}/video/upload',
      );
      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = cloudinaryUploadPreset.trim();

      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        request.files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: filename),
        );
      } else {
        request.files.add(
          await http.MultipartFile.fromPath('file', file.path, filename: filename),
        );
      }

      final streamed = await request.send().timeout(const Duration(minutes: 2));
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final url = (data['secure_url'] ?? data['url'] ?? '').toString();
        if (url.isNotEmpty) {
          final normalized = normalizeCloudinaryUrl(url);
          debugPrint('Cloud video uploaded to Cloudinary: $normalized');
          return normalized;
        }
      } else {
        String errorDetail = response.body;
        try {
          final parsed = jsonDecode(response.body);
          errorDetail = parsed['error']?['message']?.toString() ?? response.body;
        } catch (_) {}
        throw Exception('Cloudinary upload failed (${response.statusCode}): $errorDetail');
      }
    }

    // 2. Catbox.moe permanent anonymous hosting (up to 200 MB, works natively on Android/iOS/Desktop)
    // Note: Catbox POST omits CORS headers on browsers, so only attempt off-Web.
    if (!kIsWeb && fileSize <= maxCatboxBytes) {
      try {
        final uri = Uri.parse('https://catbox.moe/user/api.php');
        final request = http.MultipartRequest('POST', uri)
          ..fields['reqtype'] = 'fileupload';
        request.files.add(
          await http.MultipartFile.fromPath('fileToUpload', file.path, filename: filename),
        );

        final streamed = await request.send().timeout(const Duration(minutes: 2));
        final response = await http.Response.fromStream(streamed);
        final body = response.body.trim();
        if (response.statusCode == 200 &&
            (body.startsWith('https://') || body.startsWith('http://'))) {
          debugPrint('Cloud video uploaded to Catbox: $body');
          return body;
        }
      } catch (e) {
        debugPrint('Catbox video upload notice: $e');
      }
    }

    return null;
  }
}
