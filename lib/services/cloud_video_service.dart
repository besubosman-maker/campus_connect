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

  /// Strip accidental whitespace or surrounding quotes when pasting credentials.
  static String sanitizeCredential(String raw) {
    var cleaned = raw.trim();
    if ((cleaned.startsWith('"') && cleaned.endsWith('"')) ||
        (cleaned.startsWith("'") && cleaned.endsWith("'"))) {
      cleaned = cleaned.substring(1, cleaned.length - 1).trim();
    }
    return cleaned;
  }

  /// Interpret Cloudinary error messages into clear, actionable guidance.
  static String explainCloudinaryError(
    String rawError, {
    required String cloudName,
    required String uploadPreset,
  }) {
    final lower = rawError.toLowerCase();
    if (lower.contains('unknown api key')) {
      return 'Cloud Name "$cloudName" was not recognized by Cloudinary (or preset "$uploadPreset" is Signed). '
          'In Cloudinary, copy the exact lowercase Cloud Name from the top of your Dashboard (e.g. dxyz123abc, not your API Key or Display Name), '
          'and make sure your Upload Preset Signing Mode is set to Unsigned.';
    }
    if (lower.contains('upload preset not found')) {
      return 'Cloud Name "$cloudName" matched, but Upload Preset "$uploadPreset" was not found. '
          'Check Settings -> Upload -> Upload presets and copy the exact Preset Name.';
    }
    if (lower.contains('whitelisted for unsigned uploads') || lower.contains('unsigned')) {
      return 'Upload Preset "$uploadPreset" is currently Signed. '
          'Edit it in Cloudinary Settings -> Upload -> Upload presets and change Signing Mode to Unsigned.';
    }
    return 'Cloudinary rejected the upload: $rawError';
  }

  /// Verify Cloud Name and Unsigned Upload Preset before uploading a large video.
  /// Returns `null` if verified, or an actionable error message if misconfigured.
  static Future<String?> verifyCloudinaryConfig({
    required String cloudName,
    required String uploadPreset,
  }) async {
    final cleanCloud = sanitizeCredential(cloudName);
    final cleanPreset = sanitizeCredential(uploadPreset);

    if (cleanCloud.isEmpty || cleanPreset.isEmpty) {
      return 'Please enter both Cloud Name and Unsigned Upload Preset.';
    }
    if (cleanCloud.contains(' ') || cleanCloud.contains('@') || RegExp(r'^\d+$').hasMatch(cleanCloud)) {
      return '"$cleanCloud" does not look like a valid Cloudinary Cloud Name. '
          'Find your exact lowercase Cloud Name in Cloudinary Dashboard (e.g. dxyz123abc), not your email or numeric API Key.';
    }

    try {
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cleanCloud/video/upload');
      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = cleanPreset;
      final streamed = await request.send().timeout(const Duration(seconds: 12));
      final response = await http.Response.fromStream(streamed);

      String message = response.body;
      try {
        final decoded = jsonDecode(response.body);
        message = decoded['error']?['message']?.toString() ?? response.body;
      } catch (_) {}

      // When Cloud Name and Preset exist, Cloudinary rejects only because no 'file' was sent.
      if (message.toLowerCase().contains('missing required parameter')) {
        return null;
      }
      return explainCloudinaryError(
        message,
        cloudName: cleanCloud,
        uploadPreset: cleanPreset,
      );
    } catch (e) {
      return 'Could not reach Cloudinary to verify settings: $e';
    }
  }

  /// Save Cloudinary unsigned upload settings in memory and optionally to Firestore (admins).
  static Future<void> saveConfig({
    required String cloudName,
    required String uploadPreset,
    bool persistToFirestore = false,
  }) async {
    cloudinaryCloudName = sanitizeCredential(cloudName);
    cloudinaryUploadPreset = sanitizeCredential(uploadPreset);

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
        final explained = explainCloudinaryError(
          errorDetail,
          cloudName: cloudinaryCloudName.trim(),
          uploadPreset: cloudinaryUploadPreset.trim(),
        );
        if (response.statusCode == 400 || response.statusCode == 401) {
          throw CloudVideoSetupRequiredException(
            fileSize / (1024 * 1024),
            explained,
          );
        }
        throw Exception('Cloudinary upload failed (${response.statusCode}): $explained');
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
