import 'dart:async';

import 'package:flutter/foundation.dart';

/// One MIDI note-on / note-off event.
@immutable
class MidiNoteEvent {
  const MidiNoteEvent(this.midi, this.velocity, this.isNoteOn, [this.channel = 0]);

  /// MIDI pitch 0..127.
  final int midi;

  /// Raw MIDI velocity 0..127 (0 for note-off).
  final int velocity;

  final bool isNoteOn;

  /// MIDI channel 0..15.
  final int channel;

  /// Velocity normalized to 0.01..1.0 (0 for note-off).
  double get normalizedVelocity => isNoteOn ? (velocity / 127.0).clamp(0.01, 1.0).toDouble() : 0.0;

  @override
  bool operator ==(Object other) =>
      other is MidiNoteEvent &&
      other.midi == midi &&
      other.velocity == velocity &&
      other.isNoteOn == isNoteOn &&
      other.channel == channel;

  @override
  int get hashCode => Object.hash(midi, velocity, isNoteOn, channel);

  @override
  String toString() => 'MidiNoteEvent(${isNoteOn ? 'on' : 'off'} $midi vel=$velocity ch=$channel)';
}

/// USB & Bluetooth MIDI keyboard input hub (port of `scripts/autoload/midi_input_engine.gd`).
///
/// Platform MIDI plugins (or the desktop shell) feed raw bytes via [handleRawMidiMessage] and
/// device changes via [setConnectedDevice]; tests and on-screen demos use [injectNoteOn] /
/// [injectNoteOff] / [injectChord]. Tracks live polyphonic state ([activeNotes]), sustain
/// pedal (CC64), and All-Notes-Off (CC120/123). Never touches native code, so it is 100%
/// safe in headless `flutter test`.
class MidiInputEngine extends ChangeNotifier {
  MidiInputEngine._();

  static final MidiInputEngine instance = MidiInputEngine._();

  final StreamController<MidiNoteEvent> _noteController = StreamController<MidiNoteEvent>.broadcast();
  final StreamController<List<int>> _chordController = StreamController<List<int>>.broadcast();

  /// Every note-on / note-off.
  Stream<MidiNoteEvent> get noteStream => _noteController.stream;

  /// Sorted active MIDI set after every change (complete voicing for chord detection).
  Stream<List<int>> get chordStream => _chordController.stream;

  final Map<int, int> _active = {}; // midi -> raw velocity
  final List<String> _devices = [];
  bool _sustainPedal = false;
  MidiNoteEvent? _lastEvent;

  bool get isConnected => _devices.isNotEmpty;
  String get deviceName => _devices.isEmpty ? '' : _devices.first;
  List<String> get deviceNames => List.unmodifiable(_devices);
  bool get sustainPedal => _sustainPedal;
  MidiNoteEvent? get lastEvent => _lastEvent;

  /// Currently held notes (unmodifiable snapshot).
  Set<int> get activeNotes => Set.unmodifiable(_active.keys);

  /// Currently held notes, ascending.
  List<int> get activeMidis => _active.keys.toList()..sort();

  bool isNoteActive(int midi) => _active.containsKey(midi.clamp(0, 127));

  /// Normalized 0..1 velocity of a held note (0 when not held).
  double noteVelocity(int midi) {
    final v = _active[midi.clamp(0, 127)];
    return v == null ? 0.0 : (v / 127.0).clamp(0.01, 1.0).toDouble();
  }

  /// Marks a MIDI device as connected (`''` disconnects everything).
  void setConnectedDevice(String name) {
    final clean = name.trim();
    final next = clean.isEmpty ? <String>[] : <String>[clean];
    setConnectedDevices(next);
  }

  /// Replaces the full connected-device list.
  void setConnectedDevices(List<String> names) {
    final next = [for (final n in names) if (n.trim().isNotEmpty) n.trim()];
    if (listEquals(next, _devices)) return;
    _devices
      ..clear()
      ..addAll(next);
    if (_devices.isEmpty) clearAllNotes(notify: false);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Injection / simulation API
  // ---------------------------------------------------------------------------

  void injectNoteOn(int midi, {int velocity = 100, int channel = 0}) {
    final m = midi.clamp(0, 127);
    final ch = channel.clamp(0, 15);
    if (velocity <= 0) {
      _handleNoteOff(m, ch);
      return;
    }
    _handleNoteOn(m, velocity.clamp(1, 127), ch);
  }

  void injectNoteOff(int midi, {int channel = 0}) => _handleNoteOff(midi.clamp(0, 127), channel.clamp(0, 15));

  /// Replaces the held voicing with [midis] (releases notes not in the new chord first).
  void injectChord(List<int> midis, {int velocity = 100, int channel = 0}) {
    final ch = channel.clamp(0, 15);
    final vel = velocity.clamp(1, 127);
    final next = <int>{for (final m in midis) m.clamp(0, 127)};
    for (final old in activeMidis) {
      if (!next.contains(old)) {
        _active.remove(old);
        _emit(MidiNoteEvent(old, 0, false, ch));
      }
    }
    final ordered = next.toList()..sort();
    for (final m in ordered) {
      _active[m] = vel;
      _emit(MidiNoteEvent(m, vel, true, ch));
    }
    _emitChord();
    notifyListeners();
  }

  /// Releases every held note (All Notes Off).
  void clearAllNotes({int channel = 0, bool notify = true}) {
    _sustainPedal = false;
    if (_active.isEmpty) return;
    final prev = activeMidis;
    _active.clear();
    for (final m in prev) {
      _emit(MidiNoteEvent(m, 0, false, channel.clamp(0, 15)));
    }
    _emitChord();
    if (notify) notifyListeners();
  }

  /// Parses one raw MIDI message (`[status, data1, data2]`).
  void handleRawMidiMessage(List<int> bytes) {
    if (bytes.isEmpty) return;
    final status = bytes[0] & 0xF0;
    final ch = bytes[0] & 0x0F;
    final d1 = bytes.length > 1 ? bytes[1] & 0x7F : 0;
    final d2 = bytes.length > 2 ? bytes[2] & 0x7F : 0;
    switch (status) {
      case 0x90:
        if (d2 > 0) {
          _handleNoteOn(d1, d2, ch);
        } else {
          _handleNoteOff(d1, ch);
        }
      case 0x80:
        _handleNoteOff(d1, ch);
      case 0xB0:
        if (d1 == 64) {
          final down = d2 >= 64;
          if (down != _sustainPedal) {
            _sustainPedal = down;
            notifyListeners();
          }
        } else if (d1 == 120 || d1 == 123) {
          clearAllNotes(channel: ch);
        }
    }
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  void _handleNoteOn(int midi, int velocity, int channel) {
    _active[midi] = velocity;
    _emit(MidiNoteEvent(midi, velocity, true, channel));
    _emitChord();
    notifyListeners();
  }

  void _handleNoteOff(int midi, int channel) {
    final was = _active.remove(midi) != null;
    _emit(MidiNoteEvent(midi, 0, false, channel));
    if (was) {
      _emitChord();
      notifyListeners();
    }
  }

  void _emit(MidiNoteEvent ev) {
    _lastEvent = ev;
    if (!_noteController.isClosed) _noteController.add(ev);
  }

  void _emitChord() {
    if (!_chordController.isClosed) _chordController.add(activeMidis);
  }
}
