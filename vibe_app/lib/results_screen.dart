import 'package:flutter/material.dart';

class ResultsScreen extends StatefulWidget {
  final Map<String, dynamic> vibe;

  // Backend returns two lists
  final List<dynamic> topMatches;
  final List<dynamic> igPicks;

  // Optional notes map, ex: {"top_matches": "...", "ig_picks": "..."}
  final Map<String, dynamic>? notes;

  const ResultsScreen({
    super.key,
    required this.vibe,
    required this.topMatches,
    required this.igPicks,
    this.notes,
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  int _tabIndex = 0; // 0 = Top matches, 1 = IG picks

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFFF3E2CF);
    const accent = Color(0xFFC0573E);
    const chipBg = Color(0xFFC57C63);
    const softCard = Color(0xFFF6DFD1);
    const sub = Color(0xFF6A4A40);

    final List<dynamic> currentList = (_tabIndex == 0) ? widget.topMatches : widget.igPicks;

    final List<dynamic> displayedTracks = currentList.isNotEmpty
        ? currentList
        : List.generate(6, (_) => {
              "title": "Midnight in Paris",
              "artist": "The dreamers",
              "cover_url": null,
              "preview_url": null,
              "spotify_url": null,
            });

    final String noteText = (_tabIndex == 0)
        ? (widget.notes?["top_matches"]?.toString() ?? "")
        : (widget.notes?["ig_picks"]?.toString() ?? "");

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  const Text(
                    "Your vibe\nmatches",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 38,
                      height: 1.05,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Top row with center cat
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [

                      // Cat (replaces ring)
                      SizedBox(
                        height: 100,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Image.asset(
                            "assets/images/playful_cat.png",
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (noteText.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      noteText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: sub,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),

                  _SegmentedTabs(
                    leftLabel: "Top matches",
                    rightLabel: "IG picks",
                    selectedIndex: _tabIndex,
                    onChanged: (i) => setState(() => _tabIndex = i),
                  ),

                  const SizedBox(height: 14),

                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.only(top: 6, bottom: 10),
                      itemBuilder: (context, i) {
                        final t = displayedTracks[i] as Map<String, dynamic>;
                        final title = (t["title"] ?? "").toString();
                        final artist = (t["artist"] ?? "").toString();
                        final coverUrl = t["cover_url"]?.toString();
                        final spotifyUrl = t["spotify_url"]?.toString();
                        final previewUrl = t["preview_url"]?.toString();

                        return _TrackCard(
                          title: title.isEmpty ? "Untitled" : title,
                          artist: artist.isEmpty ? "Unknown artist" : artist,
                          coverUrl: coverUrl,
                          background: softCard,
                          onPlay: () {
                            final msg = (previewUrl != null && previewUrl.isNotEmpty)
                                ? "Preview available"
                                : (spotifyUrl != null && spotifyUrl.isNotEmpty)
                                    ? "Open in Spotify"
                                    : "No preview available";
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                          },
                        );
                      },
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemCount: displayedTracks.length,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Bottom action (tokens + latency removed)
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: chipBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        "Try another",
                        style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                    ),
                  ),

                  const SizedBox(height: 4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentedTabs extends StatelessWidget {
  final String leftLabel;
  final String rightLabel;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const _SegmentedTabs({
    required this.leftLabel,
    required this.rightLabel,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFC0573E);
    const pill = Color(0xFFC57C63);

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.35),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(0),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selectedIndex == 0 ? pill : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  leftLabel,
                  style: TextStyle(
                    color: selectedIndex == 0 ? Colors.white : accent.withOpacity(0.45),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(1),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selectedIndex == 1 ? pill : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  rightLabel,
                  style: TextStyle(
                    color: selectedIndex == 1 ? Colors.white : accent.withOpacity(0.45),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackCard extends StatelessWidget {
  final String title;
  final String artist;
  final String? coverUrl;
  final Color background;
  final VoidCallback onPlay;

  const _TrackCard({
    required this.title,
    required this.artist,
    required this.coverUrl,
    required this.background,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    const text = Color(0xFF111111);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: _Cover(coverUrl: coverUrl),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: text,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onPlay,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Colors.black,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  final String? coverUrl;
  const _Cover({required this.coverUrl});

  @override
  Widget build(BuildContext context) {
    const size = 54.0;

    if (coverUrl == null || coverUrl!.isEmpty) {
      return Container(
        width: size,
        height: size,
        color: Colors.white.withOpacity(0.55),
        alignment: Alignment.center,
        child: const Icon(Icons.music_note_rounded),
      );
    }

    return Image.network(
      coverUrl!,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: size,
        height: size,
        color: Colors.white.withOpacity(0.55),
        alignment: Alignment.center,
        child: const Icon(Icons.music_note_rounded),
      ),
    );
  }
}