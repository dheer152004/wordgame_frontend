import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nroq/services/profile_avatar_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'loads the persisted avatar bytes without requesting them again',
    () async {
      const avatarUrl = 'https://example.com/avatar.png';
      final avatarBytes = Uint8List.fromList([1, 2, 3, 4]);
      SharedPreferences.setMockInitialValues({
        ProfileAvatarCache.avatarUrlKey: avatarUrl,
        ProfileAvatarCache.avatarBytesKey: base64Encode(avatarBytes),
      });

      final result = await ProfileAvatarCache.load(avatarUrl);

      expect(result, avatarBytes);
    },
  );
}
