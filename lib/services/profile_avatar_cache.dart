import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'backend_api.dart';

class ProfileAvatarCache {
  static const String avatarUrlKey = 'profile_avatar_cache_url';
  static const String avatarBytesKey = 'profile_avatar_cache_bytes';

  static final Map<String, Uint8List> _memoryCache = {};
  static final Map<String, Future<Uint8List>> _pendingRequests = {};
  static String? _latestRequestedUrl;

  static Future<Uint8List> load(String avatarUrl) {
    final url = avatarUrl.trim();
    if (url.isEmpty) {
      throw ArgumentError.value(avatarUrl, 'avatarUrl', 'Must not be empty.');
    }

    _latestRequestedUrl = url;
    final cachedBytes = _memoryCache[url];
    if (cachedBytes != null) {
      return Future<Uint8List>.value(cachedBytes);
    }

    final pendingRequest = _pendingRequests[url];
    if (pendingRequest != null) {
      return pendingRequest;
    }

    final request = _load(url).whenComplete(() {
      _pendingRequests.remove(url);
    });
    _pendingRequests[url] = request;
    return request;
  }

  static Future<Uint8List> _load(String url) async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getString(avatarUrlKey) == url) {
      final encodedBytes = preferences.getString(avatarBytesKey);
      if (encodedBytes != null) {
        try {
          final bytes = Uint8List.fromList(base64Decode(encodedBytes));
          _memoryCache[url] = bytes;
          return bytes;
        } on FormatException {
          // Ignore corrupt cached bytes and fetch a fresh copy.
        }
      }
    }

    final bytes = await BackendApi.instance.fetchAvatarBytes(url);
    _memoryCache[url] = bytes;
    if (_latestRequestedUrl == url) {
      await preferences.setString(avatarBytesKey, base64Encode(bytes));
      await preferences.setString(avatarUrlKey, url);
    }
    return bytes;
  }
}
