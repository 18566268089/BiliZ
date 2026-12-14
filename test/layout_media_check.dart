// Standalone checks for environments where flutter_tester cannot use localhost.
import 'dart:io';

import 'package:bili_audio/layout_preferences.dart';
import 'package:bili_audio/media_presentation.dart';

void check(bool value, String message) {
  if (!value) throw StateError(message);
}

void main() {
  final initial = LayoutPreferences.restore(null, 'invalid');
  check(
    initial.groups == BrowseLayout.list && initial.items == BrowseLayout.list,
    'Both layout preferences default to list',
  );
  final groupGrid = initial.withLayout(BrowseArea.groups, BrowseLayout.grid);
  check(
    groupGrid.groups == BrowseLayout.grid &&
        groupGrid.items == BrowseLayout.list,
    'Group layout does not change content layout',
  );
  final both = groupGrid.withLayout(BrowseArea.items, BrowseLayout.grid);
  final restored = LayoutPreferences.restore(both.groups.name, both.items.name);
  check(
    restored.groups == BrowseLayout.grid && restored.items == BrowseLayout.grid,
    'Layout preferences survive restore',
  );
  check(
    restored.withLayout(BrowseArea.items, BrowseLayout.list).groups ==
        BrowseLayout.grid,
    'Switching items preserves group preference',
  );
  check(
    mediaArtworkUri('//i0.hdslb.com/test.jpg')?.scheme == 'https',
    'Protocol relative Bilibili cover',
  );
  check(
    mediaArtworkUri('http://i1.hdslb.com/img.jpg')?.scheme == 'https',
    'HTTPS artwork',
  );
  check(
    mediaArtworkUri('file:///test') == null && mediaArtworkUri('') == null,
    'Reject invalid artwork',
  );
  check(
    mediaDuration(228) == const Duration(seconds: 228),
    'Known duration before stream resolves',
  );
  check(
    mediaDuration(228, resolved: const Duration(seconds: 230)) ==
        const Duration(seconds: 230),
    'Actual stream duration wins',
  );
  check(mediaDuration(0) == null, 'Unknown duration stays unknown');
  MediaPresentation state({
    bool active = true,
    bool loading = false,
    bool requested = false,
    bool error = false,
    MediaPhase phase = MediaPhase.ready,
    bool playing = true,
  }) => MediaPresentation.resolve(
    hasItem: active,
    resolving: loading,
    playRequested: requested,
    failed: error,
    enginePhase: phase,
    enginePlaying: playing,
  );
  check(state().playing, 'Playing media triggers session state');
  check(
    state(loading: true, requested: true, playing: false).playing &&
        !state(loading: true, requested: true, error: true).playing &&
        !state(loading: true, requested: true, active: false).playing,
    'Only a pending play request with a valid item starts the service',
  );
  check(
    !state(playing: false).playing &&
        state(playing: false).phase == MediaPhase.ready,
    'Pause retains ready media state',
  );
  check(
    state(active: false).phase == MediaPhase.idle &&
        !state(active: false).playing,
    'Stop clears active session despite stale playing event',
  );
  check(
    state(loading: true).phase == MediaPhase.loading &&
        !state(loading: true).playing,
    'Track change suppresses stale playback state',
  );
  check(
    state(error: true).phase == MediaPhase.error && !state(error: true).playing,
    'Error never advertises active playback',
  );
  check(
    !state(phase: MediaPhase.completed).playing,
    'Completion is not still playing',
  );
  check(
    state(phase: MediaPhase.buffering).playing,
    'Buffering retains intent to play',
  );
  stdout.writeln(
    'PASS: independent layout preferences, metadata, playing/paused/loading/stopped/error media state',
  );
}
