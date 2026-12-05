import 'package:flutter/material.dart';
import '../models/word_Content_models.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// Main flash card widget for displaying words during swiping sessions
/// Renders the front of a flashcard with word, meaning, image, and category
/// Supports theme-aware text colors (white in dark mode, black in light mode)
class SwipeCard extends StatelessWidget {
  final ApiWord word;
  final double width;
  final double height;
  final double progress;
  final bool isDragging;
  final double wordSizeScale;
  final double meaningSizeScale;
  final double imageSizeScale;
  final bool hideMeaning;
  final Future<void> Function(ApiWord word) onShareWord;

  const SwipeCard({
    required this.word,
    required this.width,
    required this.height,
    required this.progress,
    required this.isDragging,
    this.wordSizeScale = 1,
    this.meaningSizeScale = 1,
    this.imageSizeScale = 1,
    this.hideMeaning = false,
    required this.onShareWord,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? DarkColors.textPrimary : LightColors.textPrimary;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate responsive sizes based on card height
        final compactFactor = (height / 420).clamp(0.6, 1.0);
        final horizontalPadding = height < 500 ? 10.0 : 12.0;
        final minimumWordFontSize = wordSizeScale < 1 ? 12.0 : 16.0;
        final minimumMeaningFontSize = meaningSizeScale < 1 ? 9.0 : 11.0;
        final wordFontSize = (28 * compactFactor * wordSizeScale)
            .clamp(minimumWordFontSize, 54.0)
            .toDouble();
        final meaningFontSize = (14 * compactFactor * meaningSizeScale)
            .clamp(minimumMeaningFontSize, 30.0)
            .toDouble();
        final verticalPadding = height < 500 ? 8.0 : 10.0;
        final imageSpacing = height < 500 ? 12.0 : 20.0;
        final availableTextWidth = (width - horizontalPadding * 2)
            .clamp(1.0, width)
            .toDouble();
        final textScaler = MediaQuery.textScalerOf(context);
        final wordStyle = TextStyle(
          fontWeight: FontWeight.w900,
          letterSpacing: -1.1,
          color: textColor,
          fontSize: wordFontSize,
        );
        final meaningStyle = TextStyle(
          fontWeight: FontWeight.w700,
          height: 1.35,
          color: textColor,
          fontSize: meaningFontSize,
        );
        final wordPainter = TextPainter(
          text: TextSpan(text: word.word, style: wordStyle),
          textDirection: Directionality.of(context),
          textScaler: textScaler,
          maxLines: 2,
          ellipsis: '…',
        )..layout(maxWidth: availableTextWidth);
        final meaningHeight = hideMeaning
            ? 0.0
            : (TextPainter(
                text: TextSpan(text: word.meaning, style: meaningStyle),
                textDirection: Directionality.of(context),
                textScaler: textScaler,
                maxLines: 3,
                ellipsis: '…',
              )..layout(maxWidth: availableTextWidth)).height;
        final wordSlotHeight = wordPainter.height
            .clamp(0.0, height * 0.22)
            .toDouble();
        final meaningSlotHeight = meaningHeight
            .clamp(0.0, height * 0.28)
            .toDouble();
        final availableImageHeight =
            (height -
                    verticalPadding -
                    6 -
                    32 -
                    2 -
                    imageSpacing -
                    wordSlotHeight -
                    6 -
                    meaningSlotHeight)
                .clamp(0.0, double.infinity)
                .toDouble();
        final availableImageWidth =
            (constraints.maxWidth - horizontalPadding * 2)
                .clamp(0.0, double.infinity)
                .toDouble();
        final imageSize = (height * 0.72 * imageSizeScale)
            .clamp(80.0, 420.0)
            .clamp(0.0, availableImageWidth)
            .clamp(0.0, availableImageHeight)
            .toDouble();

        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: AppThemeColors.card(context),
            borderRadius: BorderRadius.circular(34),
            boxShadow: [],
            border: Border.all(color: AppThemeColors.divider(context)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: Stack(
              children: [
                Positioned(
                  left: -60,
                  top: -60,
                  child: Container(
                    width: 190,
                    height: 190,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? AppThemeColors.primarySoft(context)
                          : LightColors.primaryLight.withAlpha(120),
                    ),
                  ),
                ),
                Positioned(
                  right: -40,
                  bottom: -30,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? AppThemeColors.accentCyan(context).withAlpha(20)
                          : AppThemeColors.planCardBlue(context).withAlpha(25),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    verticalPadding,
                    horizontalPadding,
                    6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: CategoryPill(
                              label: word.categoryName,
                              maxLines: 1,
                            ),
                          ),
                          Row(
                            children: [
                              SizedBox(
                                width: 32,
                                height: 32,
                                child: IconButton(
                                  tooltip: 'Share word',
                                  onPressed: () => onShareWord(word),
                                  icon: const Icon(
                                    Icons.share_outlined,
                                    size: 18,
                                  ),
                                  color: AppThemeColors.textPrimary(context),
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                              Icon(
                                isDragging
                                    ? Icons.swipe_rounded
                                    : Icons.touch_app_rounded,
                                color: AppThemeColors.textPrimary(context),
                                size: 18,
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Expanded(
                        child: Center(
                          child: CardImage(
                            // Prioritize: images[0] (first image from array) > wordImageUrl (fallback)
                            // This provides better visual variety by using the primary image
                            imageUrl: word.images.isNotEmpty
                                ? word.images.first.imageUrl
                                : word.wordImageUrl,
                            size: imageSize,
                          ),
                        ),
                      ),
                      SizedBox(height: imageSpacing),
                      SizedBox(
                        width: double.infinity,
                        height: wordSlotHeight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: availableTextWidth,
                            child: Text(
                              word.word,
                              style: wordStyle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (!hideMeaning)
                        SizedBox(
                          width: double.infinity,
                          height: meaningSlotHeight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.topLeft,
                            child: SizedBox(
                              width: availableTextWidth,
                              child: Text(
                                word.meaning,
                                style: meaningStyle,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Wrapper for backdrop cards with transform animations
/// Applies translate, rotate, and scale transforms to create layered stack effect
/// Used to show cards that appear behind the main swipe card during gestures
class StackCardBackdrop extends StatelessWidget {
  final ApiWord word;
  final double width;
  final double height;
  final double scale; // Scaling factor for layer effect
  final double rotation; // Rotation angle for staggered appearance
  final Offset offset; // Translation offset for positioning
  final double wordSizeScale;
  final double meaningSizeScale;
  final double imageSizeScale;
  final bool hideMeaning;

  const StackCardBackdrop({
    required this.word,
    required this.width,
    required this.height,
    required this.scale,
    required this.rotation,
    required this.offset,
    this.wordSizeScale = 1,
    this.meaningSizeScale = 1,
    this.imageSizeScale = 1,
    this.hideMeaning = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: offset,
      child: Transform.rotate(
        angle: rotation,
        child: Transform.scale(
          scale: scale,
          child: Opacity(
            opacity: 0.55,
            child: BackdropCard(
              word: word,
              width: width,
              height: height,
              wordSizeScale: wordSizeScale,
              meaningSizeScale: meaningSizeScale,
              imageSizeScale: imageSizeScale,
              hideMeaning: hideMeaning,
            ),
          ),
        ),
      ),
    );
  }
}

/// Background cards visible during swiping interactions
/// Displays word preview with reduced opacity (55%) to show layered effect
/// Shows images in background cards to provide visual context while swiping
class BackdropCard extends StatelessWidget {
  final ApiWord word;
  final double width;
  final double height;
  final double wordSizeScale;
  final double meaningSizeScale;
  final double imageSizeScale;
  final bool hideMeaning;

  const BackdropCard({
    required this.word,
    required this.width,
    required this.height,
    this.wordSizeScale = 1,
    this.meaningSizeScale = 1,
    this.imageSizeScale = 1,
    this.hideMeaning = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = AppThemeColors.textPrimary(context);

    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppThemeColors.card(context),
          borderRadius: BorderRadius.circular(34),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(20),
              blurRadius: 18,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(34),
          child: Stack(
            children: [
              Positioned(
                left: -45,
                top: -45,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppThemeColors.challengeCard(context).withAlpha(100),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CategoryPill(label: word.categoryName, maxLines: 1),
                    const SizedBox(height: 6),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, imageConstraints) {
                          final maxImageSize =
                              imageConstraints.maxWidth <
                                  imageConstraints.maxHeight
                              ? imageConstraints.maxWidth
                              : imageConstraints.maxHeight;
                          final scaledImageSize = (height * 0.4)
                              .clamp(0.0, double.infinity)
                              .toDouble();
                          final imageSize = (scaledImageSize * imageSizeScale)
                              .clamp(0.0, maxImageSize)
                              .toDouble();
                          return Center(
                            child: CardImage(
                              imageUrl: word.images.isNotEmpty
                                  ? word.images.first.imageUrl
                                  : word.wordImageUrl,
                              size: imageSize,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      word.word,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 24 * wordSizeScale,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (!hideMeaning) ...[
                      const SizedBox(height: 4),
                      Text(
                        word.meaning,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13 * meaningSizeScale,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
