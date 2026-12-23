import 'package:flutter/material.dart';
import '../../../models/word_Content_models.dart';
import '../../../services/audio_service.dart';
import '../../../services/backend_api.dart';
import '../../../theme/app_theme.dart';

class WordOfTheDayCard extends StatefulWidget {
  final ValueChanged<ApiWord> onWordTap;

  const WordOfTheDayCard({super.key, required this.onWordTap});

  @override
  WordOfTheDayCardState createState() => WordOfTheDayCardState();
}

class WordOfTheDayCardState extends State<WordOfTheDayCard> {
  final AudioService _audioService = AudioService();
  late Future<ApiWord> _wordOfTheDay;
  ApiWord? _lastLoadedWord;
  bool _isPlayingAudio = false;

  @override
  void initState() {
    super.initState();
    _wordOfTheDay = _loadWordOfTheDay();
  }

  Future<ApiWord> _loadWordOfTheDay() async {
    final word = await BackendApi.instance.fetchWordOfTheDay();
    _lastLoadedWord = word;
    return word;
  }

  Future<void> refresh() async {
    final refreshedWord = _loadWordOfTheDay();
    setState(() {
      _wordOfTheDay = refreshedWord;
    });
    await refreshedWord;
  }

  Future<void> _togglePronunciation(ApiWord? word) async {
    if (_isPlayingAudio) {
      await _audioService.stop();
      if (mounted) {
        setState(() => _isPlayingAudio = false);
      }
      return;
    }

    if (word == null || word.word.trim().isEmpty) return;

    setState(() => _isPlayingAudio = true);
    try {
      await _audioService.speak(word.word);
      while (_audioService.isPlaying) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
    } catch (error) {
      debugPrint('Error playing word pronunciation: $error');
    } finally {
      if (mounted) {
        setState(() => _isPlayingAudio = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ApiWord>(
      future: _wordOfTheDay,
      builder: (context, snapshot) {
        final compact = MediaQuery.sizeOf(context).width < 400;
        final horizontalPadding = compact ? 16.0 : 20.0;
        final word = snapshot.data ?? _lastLoadedWord;
        final imageUrl = word != null && word.images.isNotEmpty
            ? word.images.first.imageUrl.trim()
            : '';

        return Container(
          height: 190,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: Colors.white.withAlpha(16)),
          ),
          clipBehavior: Clip.hardEdge,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF2563EB),
                      Color(0xFF1D4ED8),
                      Color(0xFF3B82F6),
                    ],
                  ),
                ),
              ),
              if (imageUrl.isNotEmpty)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: 0.9,
                      heightFactor: 1,
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.transparent,
                            Colors.transparent,
                            Colors.black,
                          ],
                          stops: [0, 0.1, 0.52],
                        ).createShader(bounds),
                        child: Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          alignment: Alignment.centerRight,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xB5112B65),
                      Color(0x141D4ED8),
                      Color(0x003B82F6),
                    ],
                    stops: [0, 0.42, 1],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'WORD OF THE DAY',
                      style: TextStyle(
                        color: Color.fromARGB(179, 255, 255, 255),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            word?.word ??
                                (snapshot.hasError
                                    ? 'Unavailable'
                                    : 'Loading...'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.sectionTitle.copyWith(
                              fontSize: compact ? 24 : 28,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _isPlayingAudio
                              ? 'Stop pronunciation'
                              : 'Listen to pronunciation',
                          onPressed: word == null
                              ? null
                              : () => _togglePronunciation(word),
                          icon: Icon(
                            _isPlayingAudio
                                ? Icons.stop_circle_outlined
                                : Icons.volume_up_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      word?.meaning ??
                          (snapshot.hasError
                              ? 'Could not load today\'s word.'
                              : 'Loading today\'s word...'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.greetingDate.copyWith(
                        fontSize: 13,
                        color: Colors.white.withAlpha(220),
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: Material(
                        color: Colors.white.withAlpha(38),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Open word flashcard',
                          onPressed: word == null
                              ? null
                              : () => widget.onWordTap(word),
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 21,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
