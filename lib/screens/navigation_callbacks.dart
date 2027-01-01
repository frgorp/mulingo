import 'package:flutter/foundation.dart';

/// Shared navigation contract passed from `MainShell` into every hub & screen
/// so individual screens stay cleanly decoupled while integrating seamlessly.
class MulingoRouter {
  const MulingoRouter({
    this.onStartLesson,
    this.onStartDailyPitch,
    this.onStartSmartReview,
    this.onOpenSongsSubtab,
    this.onOpenPracticeSubtab,
    this.onOpenProfile,
    this.onSwitchTab,
    this.onOpenKaraokeSong,
    this.onOpenSongbookSong,
    this.onOpenWorldScales,
  });

  /// Tab indices matching MainShell's 5 primary destinations.
  static const int tabLearn = 0;
  static const int tabSongs = 1;
  static const int tabPractice = 2;
  static const int tabCreate = 3;
  static const int tabProgress = 4;

  /// SongsHub sub-tab indices.
  static const int songsSubSongbook = 0;
  static const int songsSubPop = 1;
  static const int songsSubKaraoke = 2;
  static const int songsSubDuet = 3;

  /// PracticeHub sub-tab indices.
  static const int practiceSubDailyPitch = 0;
  static const int practiceSubSightRead = 1;
  static const int practiceSubStudio = 2;
  static const int practiceSubCompose = 3;

  final void Function(Map<String, dynamic> lesson, {String? instrumentId})?
      onStartLesson;
  final VoidCallback? onStartDailyPitch;
  final VoidCallback? onStartSmartReview;
  final void Function(int subtabIndex)? onOpenSongsSubtab;
  final void Function(int subtabIndex)? onOpenPracticeSubtab;
  final VoidCallback? onOpenProfile;
  final void Function(int tabIndex)? onSwitchTab;
  final void Function(String? songId)? onOpenKaraokeSong;
  final void Function(String? songId)? onOpenSongbookSong;
  final VoidCallback? onOpenWorldScales;

  void startLesson(Map<String, dynamic> lesson, {String? instrumentId}) =>
      onStartLesson?.call(lesson, instrumentId: instrumentId);

  void startDailyPitch() => onStartDailyPitch?.call();
  void startSmartReview() => onStartSmartReview?.call();
  void openSongsSubtab(int index) => onOpenSongsSubtab?.call(index);
  void openPracticeSubtab(int index) => onOpenPracticeSubtab?.call(index);
  void openProfile() => onOpenProfile?.call();
  void switchTab(int index) => onSwitchTab?.call(index);
  void openKaraokeSong([String? songId]) => onOpenKaraokeSong?.call(songId);
  void openSongbookSong([String? songId]) => onOpenSongbookSong?.call(songId);
  void openWorldScales() => onOpenWorldScales?.call();
}
