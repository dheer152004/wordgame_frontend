import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../services/profile_avatar_cache.dart';
import '../../../../theme/app_theme.dart';

class ProfileAvatarPreview extends StatefulWidget {
  final String avatarUrl;
  final double size;

  const ProfileAvatarPreview({
    super.key,
    required this.avatarUrl,
    this.size = 88,
  });

  @override
  State<ProfileAvatarPreview> createState() => _ProfileAvatarPreviewState();
}

class _ProfileAvatarPreviewState extends State<ProfileAvatarPreview> {
  late Future<Uint8List>? _avatarBytesFuture;

  @override
  void initState() {
    super.initState();
    _avatarBytesFuture = _loadAvatar(widget.avatarUrl);
  }

  @override
  void didUpdateWidget(covariant ProfileAvatarPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatarUrl != widget.avatarUrl) {
      _avatarBytesFuture = _loadAvatar(widget.avatarUrl);
    }
  }

  Future<Uint8List>? _loadAvatar(String url) =>
      url.trim().isEmpty ? null : ProfileAvatarCache.load(url);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: AppThemeColors.challengeCard(context),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppThemeColors.challengeCard(context).withAlpha(72),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
          border: Border.all(color: AppThemeColors.divider(context)),
        ),
        child: ClipOval(
          child: _avatarBytesFuture != null
              ? FutureBuilder<Uint8List>(
                  future: _avatarBytesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }

                    if (snapshot.hasData) {
                      return Image.memory(
                        snapshot.data!,
                        key: ValueKey(widget.avatarUrl),
                        fit: BoxFit.cover,
                      );
                    }

                    return Image.network(
                      widget.avatarUrl,
                      key: ValueKey('fallback-${widget.avatarUrl}'),
                      width: widget.size,
                      height: widget.size,
                      fit: BoxFit.cover,
                      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.person,
                        size: 40,
                        color: AppThemeColors.textOnPrimary(context),
                      ),
                    );
                  },
                )
              : Icon(
                  Icons.person,
                  size: 40,
                  color: AppThemeColors.textOnPrimary(context),
                ),
        ),
      ),
    );
  }
}
