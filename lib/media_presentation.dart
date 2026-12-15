String mediaLine(String value) => value.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Pure media metadata helpers used by both the app and Android media session.
Uri? mediaArtworkUri(String raw) {
  final value = raw.trim();
  final uri = Uri.tryParse(value.startsWith('//') ? 'https:$value' : value);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
  if (uri.scheme == 'https') return uri;
  if (uri.scheme == 'http') return uri.replace(scheme: 'https');
  return null;
}

Duration? mediaDuration(int seconds, {Duration? resolved}) {
  if (resolved != null && resolved > Duration.zero) return resolved;
  return seconds > 0 ? Duration(seconds: seconds) : null;
}

/// A stale audio-engine event must not advertise a removed/loading track.
enum MediaPhase { idle, loading, buffering, ready, completed, error }

class MediaPresentation {
  const MediaPresentation(this.phase, this.playing);
  final MediaPhase phase;
  final bool playing;

  factory MediaPresentation.resolve({
    required bool hasItem,
    required bool resolving,
    bool playRequested = false,
    required bool failed,
    required MediaPhase enginePhase,
    required bool enginePlaying,
  }) {
    if (!hasItem) return const MediaPresentation(MediaPhase.idle, false);
    if (failed) return const MediaPresentation(MediaPhase.error, false);
    // Start the media service while the initiating activity is still visible.
    if (resolving) return MediaPresentation(MediaPhase.loading, playRequested);
    return MediaPresentation(
      enginePhase,
      enginePlaying &&
          enginePhase != MediaPhase.idle &&
          enginePhase != MediaPhase.completed &&
          enginePhase != MediaPhase.error,
    );
  }
}
