// Interactive custom-painted 4-string Ukulele Fretboard & Chord Diagram
// (port of `scripts/widgets/ukulele_fretboard_widget.gd`).
//
// Re-entrant G-C-E-A tuning on a warm Hawaiian koa board with pearl inlays,
// cream nut, seafoam-teal finger dots/guide rings, Natural Swipe-to-Strum
// (`onStrummed` + `onStrumDirection`), tap-to-place chord building
// (`chordBuildMode` / `onFretsChanged`), `targetChord` diagrams, numbered
// `fingerHints`, amber `anchorStrings` rings and a `capoFret` bar.
//
// Shares the gesture/paint engine with `GuitarFretboardWidget`
// (see [FrettedBoardWidget]).

import 'guitar_fretboard_widget.dart';

export 'guitar_fretboard_widget.dart' show FretboardMode, FrettedBoardState, FretboardConfig;

/// Interactive 4-string ukulele fretboard & chord diagram (G-C-E-A).
class UkuleleFretboardWidget extends FrettedBoardWidget {
  const UkuleleFretboardWidget({
    super.key,
    super.mode,
    super.chordBuildMode,
    super.targetChord,
    super.frets,
    super.guideFrets,
    super.fingerHints,
    super.anchorStrings,
    super.capoFret,
    super.startFret,
    super.numFrets,
    super.showStringNames,
    super.highlightString,
    super.title,
    super.autoPlayAudio,
    super.onNotePressed,
    super.onStrummed,
    super.onStrumDirection,
    super.onFretsChanged,
    super.onStringFretTapped,
    super.height,
  }) : super(config: FretboardConfig.ukulele);

  static const int numStrings = 4;
}

/// State type for `GlobalKey<UkuleleFretboardState>`.
typedef UkuleleFretboardState = FrettedBoardState;
