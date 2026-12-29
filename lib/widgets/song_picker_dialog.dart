import 'package:flutter/material.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/duet_catalog.dart';
import '../data/pop_song_catalog.dart';
import '../data/songbook_catalog.dart';
import '../services/sheet_music_scanner.dart';
import '../state/app_state.dart';
import 'nav_icon_widget.dart';

/// Picker modes supported by [SongPickerDialog].
class SongPickerMode {
  SongPickerMode._();
  static const String songbook = 'songbook';
  static const String pop = 'pop';
  static const String duet = 'duet';
  static const String world = 'world';
}

/// One selectable card in the picker.
class SongPickerItem {
  const SongPickerItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.color,
    this.stars = 0,
    this.level = 0,
    this.actionVerb = 'Play',
    this.imported = false,
    this.searchFields = const [],
  });

  final String id;
  final String title;
  final String subtitle;
  final String badge;
  final Color color;
  final int stars;
  final int level;
  final String actionVerb;
  final bool imported;
  final List<String> searchFields;
}

/// Responsive searchable full-screen modal picker for the Global Songbook, Pop
/// Band songs, Duet pieces and World Cultural Scales (1:1 port of Godot
/// `SongPickerDialog`). Zero overflow from `360×740` phones to desktop.
///
/// Use [SongPickerDialog.show] to open it: resolves to the selected item ID
/// (`String`), `{'action': 'import'}` when `+ Import Sheet` is tapped, or
/// `null` when closed.
class SongPickerDialog extends StatefulWidget {
  const SongPickerDialog({
    super.key,
    this.mode = SongPickerMode.songbook,
    this.currentId = '',
    this.onSelected,
    this.onImportRequested,
    this.onClose,
    this.onDeleted,
  });

  final String mode;
  final String currentId;
  final ValueChanged<String>? onSelected;
  final VoidCallback? onImportRequested;
  final VoidCallback? onClose;
  final ValueChanged<String>? onDeleted;

  static const double smallMobileBreakpoint = 560.0;
  static const List<Map<String, dynamic>> levelDefs = [
    {'id': 0, 'full': 'All Levels', 'short': 'All'},
    {'id': 1, 'full': 'Lv 1: First Songs', 'short': 'Lv 1'},
    {'id': 2, 'full': 'Lv 2: Folk & Fun', 'short': 'Lv 2'},
    {'id': 3, 'full': 'Lv 3: World & Pop', 'short': 'Lv 3'},
    {'id': 4, 'full': 'Lv 4: Showpieces', 'short': 'Lv 4'},
  ];

  static Color levelColor(int lv) => lv == 1
      ? UITheme.green
      : (lv == 2 ? UITheme.blue : (lv == 3 ? UITheme.orange : UITheme.red));

  /// Opens the picker as a modal dialog.
  static Future<dynamic> show(
    BuildContext context, {
    String mode = SongPickerMode.songbook,
    String currentId = '',
  }) {
    return showGeneralDialog<dynamic>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close song picker',
      barrierColor: const Color.fromRGBO(36, 31, 26, 0.50),
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (ctx, a1, a2) => SongPickerDialog(
        mode: mode,
        currentId: currentId,
        onSelected: (id) => Navigator.of(ctx).pop(id),
        onImportRequested: () =>
            Navigator.of(ctx).pop(<String, dynamic>{'action': 'import'}),
        onClose: () => Navigator.of(ctx).pop(),
      ),
      transitionBuilder: (ctx, anim, a2, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
      ),
    );
  }

  static Future<dynamic> showSongbook(BuildContext context, String currentSongId) =>
      show(context, mode: SongPickerMode.songbook, currentId: currentSongId);
  static Future<dynamic> showPop(BuildContext context, String currentSongId) =>
      show(context, mode: SongPickerMode.pop, currentId: currentSongId);
  static Future<dynamic> showDuet(BuildContext context, String currentSongId) =>
      show(context, mode: SongPickerMode.duet, currentId: currentSongId);
  static Future<dynamic> showWorldScales(BuildContext context, String currentScaleId) =>
      show(context, mode: SongPickerMode.world, currentId: currentScaleId);

  /// Builds every item for [mode] (before search / filters for non-songbook).
  static List<SongPickerItem> buildItems(
    String mode, {
    int levelFilter = 0,
    String regionFilter = 'all',
  }) {
    final inst = AppState.instance.activeInstrument;
    final out = <SongPickerItem>[];
    switch (mode) {
      case SongPickerMode.pop:
        for (final s in PopSongCatalog.songs) {
          final sid = '${s['id']}';
          final title = '${s['title'] ?? sid}';
          final vibe = '${s['vibe'] ?? ''}';
          out.add(SongPickerItem(
            id: sid,
            title: title,
            subtitle: '$vibe  ·  ${(s['bpm'] as num?)?.toInt() ?? 96} BPM',
            badge: 'POP',
            color: UITheme.red,
            stars: AppState.instance.getLessonStars('pop_$sid', instrumentId: inst),
            searchFields: [title, vibe],
          ));
        }
      case SongPickerMode.duet:
        for (final s in DuetCatalog.songs) {
          final sid = '${s['id']}';
          final title = '${s['title'] ?? sid}';
          final sub = '${s['subtitle'] ?? ''}';
          out.add(SongPickerItem(
            id: sid,
            title: title,
            subtitle: '$sub  ·  ${(s['bpm'] as num?)?.toInt() ?? 96} BPM',
            badge: s['is_free_jam'] == true ? 'JAM' : '2P',
            color: UITheme.purple,
            searchFields: [title, sub],
          ));
        }
      case SongPickerMode.world:
        for (final wid in MusicTheory.worldScaleOrder) {
          final ws = MusicTheory.worldScales[wid];
          if (ws == null) continue;
          final name = '${ws['name'] ?? wid}';
          final culture = '${ws['culture'] ?? ''}';
          final formula = '${ws['formula'] ?? ''}';
          out.add(SongPickerItem(
            id: wid,
            title: name,
            subtitle: '$culture  ·  $formula',
            badge: culture.length >= 3
                ? culture.substring(0, 3).toUpperCase()
                : culture.toUpperCase(),
            color: ws['color'] is Color ? ws['color'] as Color : UITheme.teal,
            actionVerb: 'Select',
            searchFields: [name, culture, formula],
          ));
        }
      default:
        for (final s in SongbookCatalog.filterSongs(levelFilter, regionFilter)) {
          final sid = '${s['id']}';
          final title = '${s['title'] ?? sid}';
          final culture = '${s['culture'] ?? ''}';
          final scaleTag = '${s['scale_tag'] ?? ''}';
          final keySig = '${s['key_signature'] ?? 'C'}'.trim();
          final timeSig = '${s['time_signature'] ?? ''}'.trim();
          final lv = (s['level'] as num?)?.toInt() ?? 1;
          final lh = s['lh_notes'];
          final hasLh = lh is List && lh.isNotEmpty;
          var sub = '$culture  ·  $scaleTag';
          if (hasLh || (keySig.isNotEmpty && keySig != 'C')) {
            final meta = <String>[
              if (keySig.isNotEmpty) 'Key $keySig',
              if (timeSig.isNotEmpty) timeSig,
              if (hasLh) '2-Hand',
            ];
            sub = '${meta.join(' · ')}  ·  $culture';
          }
          out.add(SongPickerItem(
            id: sid,
            title: title,
            subtitle: sub,
            badge: 'Lv $lv',
            color: levelColor(lv),
            level: lv,
            stars: AppState.instance
                .getLessonStars('songbook_$sid', instrumentId: inst),
            imported: '${s['region'] ?? ''}' == 'imported' || s['imported'] == true,
            searchFields: [title, culture, scaleTag, keySig],
          ));
        }
    }
    return out;
  }

  static bool matchesSearch(SongPickerItem item, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    for (final f in item.searchFields) {
      if (f.toLowerCase().contains(q)) return true;
    }
    return false;
  }

  @override
  State<SongPickerDialog> createState() => SongPickerDialogState();
}

class SongPickerDialogState extends State<SongPickerDialog> {
  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();
  int _levelFilter = 0;
  String _regionFilter = 'all';

  int get levelFilter => _levelFilter;
  String get regionFilter => _regionFilter;

  /// Currently visible items after filters + live search.
  List<SongPickerItem> get visibleItems => [
        for (final it in SongPickerDialog.buildItems(widget.mode,
            levelFilter: _levelFilter, regionFilter: _regionFilter))
          if (SongPickerDialog.matchesSearch(it, _search.text)) it,
      ];

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void setLevelFilter(int lv) => setState(() => _levelFilter = lv);
  void setRegionFilter(String rid) => setState(() => _regionFilter = rid);

  String get _title {
    switch (widget.mode) {
      case SongPickerMode.pop:
        return 'Choose a Pop Band Song';
      case SongPickerMode.duet:
        return 'Choose a Duet Piece (${DuetCatalog.songs.length} Duets)';
      case SongPickerMode.world:
        return 'World Cultural Scales (${MusicTheory.worldScaleOrder.length} Traditions)';
      default:
        return 'Choose a Song (${SongbookCatalog.getAllSongs().length} Songs)';
    }
  }

  String get _subtitle {
    switch (widget.mode) {
      case SongPickerMode.pop:
        return 'Multi-section Verse / Pre-Chorus / Chorus pop arrangements with live drums & bass!';
      case SongPickerMode.duet:
        return 'Two-part arrangements (plus Free Jam!) with independent instruments & difficulty.';
      case SongPickerMode.world:
        return 'Explore authentic scales from China, Japan, India, Middle East, Spain, Ireland & Blues.';
      default:
        return 'Search or filter by skill level & culture — or import MusicXML, MIDI & sheet photos!';
    }
  }

  String get _placeholder {
    switch (widget.mode) {
      case SongPickerMode.pop:
        return 'Search pop songs or vibes...';
      case SongPickerMode.duet:
        return 'Search duet pieces...';
      case SongPickerMode.world:
        return 'Search scales or cultures...';
      default:
        return 'Search songs, cultures, or keys...';
    }
  }

  String _emptyMessage() {
    final q = _search.text.trim();
    switch (widget.mode) {
      case SongPickerMode.pop:
        return 'No pop songs match your search.';
      case SongPickerMode.duet:
        return 'No duets match your search.';
      case SongPickerMode.world:
        return 'No scales match your search.';
      default:
        return q.isNotEmpty
            ? "No songs match '$q' — try clearing search or switching filters!"
            : "No songs match this filter yet — try 'All Cultures' or click '+ Import Sheet'!";
    }
  }

  void _select(String id) => widget.onSelected?.call(id);

  Future<void> _delete(SongPickerItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${item.title}"?', style: UITheme.displayStyle(size: 18)),
        content: Text('This removes the imported song from your Songbook.',
            style: UITheme.bodyStyle(size: 14, color: UITheme.textMuted)),
        actions: [
          StorybookOutlineButton(
            label: 'Keep',
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          StorybookButton(
            key: const Key('song_picker_confirm_delete'),
            label: 'Delete',
            fillColor: UITheme.red,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (ok != true) return;
    SheetMusicScanner.deleteImportedSong(item.id);
    widget.onDeleted?.call(item.id);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final vp = MediaQuery.sizeOf(context);
    final smallMob = vp.width < SongPickerDialog.smallMobileBreakpoint;
    final cardW = smallMob
        ? (vp.width - 16).clamp(280.0, double.infinity)
        : (vp.width - 24).clamp(280.0, 960.0);
    final cardH = smallMob
        ? (vp.height - 24).clamp(360.0, double.infinity)
        : (vp.height - 24).clamp(360.0, 640.0);

    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: SizedBox(
          width: cardW.toDouble(),
          height: cardH.toDouble(),
          child: StorybookCard(
            key: const Key('song_picker_card'),
            color: UITheme.bgSurface,
            borderColor: UITheme.borderSoft,
            radius: smallMob ? 20 : 22,
            padding: EdgeInsets.all(smallMob ? 12 : 18),
            child: LayoutBuilder(builder: (context, c) {
              return _buildBody(c.maxWidth, vp.width, smallMob);
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(double innerW, double vpW, bool smallMob) {
    final stackHeader = vpW < 680;
    final isSongbook = widget.mode == SongPickerMode.songbook;

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_title, style: UITheme.displayStyle(size: 21)),
        const SizedBox(height: 2),
        Text(_subtitle,
            style: UITheme.bodyStyle(
                size: smallMob ? 14 : 13, color: UITheme.textMuted)),
      ],
    );

    final actions = Row(
      mainAxisSize: stackHeader ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (isSongbook)
          (stackHeader && smallMob)
              ? Expanded(child: _importButton(smallMob))
              : _importButton(smallMob),
        if (isSongbook) const SizedBox(width: 8),
        StorybookSoftButton(
          key: const Key('song_picker_close'),
          label: 'Close',
          onPressed: widget.onClose,
          tintBg: UITheme.bgSubtle,
          textColor: UITheme.textDark,
          fontSize: smallMob ? 15 : 13,
          radius: 12,
          height: smallMob ? 46 : 40,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        ),
      ],
    );

    final header = stackHeader
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [titleBlock, const SizedBox(height: 10), actions],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: titleBlock),
              const SizedBox(width: 10),
              actions
            ],
          );

    final searchField = SizedBox(
      height: smallMob ? 48 : 42,
      child: TextField(
        key: const Key('song_picker_search'),
        controller: _search,
        onChanged: (_) => setState(() {}),
        style: UITheme.bodyStyle(size: smallMob ? 16 : 14),
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          hintText: _placeholder,
          isDense: true,
          fillColor: UITheme.bgSubtle,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          prefixIcon: const Icon(Icons.search_rounded, color: UITheme.textMuted, size: 20),
          prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 32),
          suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 32),
          suffixIcon: _search.text.isEmpty
              ? null
              : InkWell(
                  key: const Key('song_picker_search_clear'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => setState(() => _search.clear()),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.close_rounded, size: 18, color: UITheme.textMuted),
                  ),
                ),
        ),
      ),
    );

    final items = visibleItems;
    final cols = vpW >= 720 ? 2 : 1;
    const gap = 10.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: 10),
        searchField,
        const SizedBox(height: 10),
        Expanded(
          child: Scrollbar(
            controller: _scroll,
            child: SingleChildScrollView(
              key: const Key('song_picker_scroll'),
              controller: _scroll,
              child: LayoutBuilder(builder: (context, c) {
                final w = c.maxWidth;
                final cardW = cols == 2 ? (w - gap) / 2 : w;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isSongbook) ...[
                      _buildFilters(smallMob),
                      const SizedBox(height: 10),
                    ],
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          _emptyMessage(),
                          key: const Key('song_picker_empty'),
                          style: UITheme.bodyStyle(size: 15, color: UITheme.textMuted),
                        ),
                      )
                    else
                      Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final it in items)
                            SizedBox(width: cardW, child: _buildItemCard(it, smallMob)),
                        ],
                      ),
                  ],
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _importButton(bool smallMob) => StorybookButton(
        key: const Key('song_picker_import'),
        label: '+ Import Sheet',
        onPressed: widget.onImportRequested,
        fillColor: UITheme.purple,
        shadowColor: UITheme.purpleShadow,
        fontSize: smallMob ? 15 : 13,
        radius: 12,
        height: smallMob ? 46 : 40,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      );

  Widget _buildFilters(bool smallMob) {
    final chipH = smallMob ? 44.0 : 36.0;
    final chipFs = smallMob ? 14.0 : 12.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final lv in SongPickerDialog.levelDefs)
              StorybookSegmentedButton(
                key: Key('song_picker_level_${lv['id']}'),
                label: '${smallMob ? lv['short'] : lv['full']}',
                active: _levelFilter == lv['id'],
                onPressed: () => setLevelFilter(lv['id'] as int),
                accent: UITheme.red,
                fontSize: chipFs,
                height: chipH,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final reg in SongbookCatalog.regionFilters)
              StorybookSegmentedButton(
                key: Key('song_picker_region_${reg['id']}'),
                label: reg['id'] == 'imported'
                    ? 'My Sheets & Files'
                    : '${reg['label']}',
                active: _regionFilter == reg['id'],
                onPressed: () => setRegionFilter('${reg['id']}'),
                accent: UITheme.blue,
                fontSize: chipFs,
                height: chipH,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildItemCard(SongPickerItem it, bool smallMob) {
    final isSel = it.id == widget.currentId;
    final bg = isSel ? Color.lerp(it.color, UITheme.bgSurface, 0.89)! : UITheme.bgSurface;
    final border = isSel ? it.color : UITheme.borderHairline;
    final actColor = it.color;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('song_picker_item_${it.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => _select(it.id),
        child: Ink(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              top: BorderSide(color: border, width: isSel ? 2 : 1.2),
              left: BorderSide(color: border, width: isSel ? 2 : 1.2),
              right: BorderSide(color: border, width: isSel ? 2 : 1.2),
              bottom: BorderSide(color: border, width: isSel ? 3 : 2.2),
            ),
            boxShadow: const [
              BoxShadow(color: UITheme.shadowWarm, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 54),
                  child: StorybookPill(
                    text: it.badge,
                    backgroundColor: it.color,
                    fontSize: 12,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        it.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: UITheme.displayStyle(size: smallMob ? 17 : 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        it.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: UITheme.bodyStyle(
                            size: smallMob ? 14 : 12, color: UITheme.textMuted),
                      ),
                      if (it.stars > 0 || it.imported) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (it.stars > 0)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (int i = 0; i < 3; i++)
                                    Icon(
                                      i < it.stars
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      size: 16,
                                      color: i < it.stars
                                          ? UITheme.yellow
                                          : UITheme.borderSoft,
                                    ),
                                ],
                              ),
                            if (it.imported)
                              const StorybookPill(
                                text: 'IMPORTED',
                                backgroundColor: UITheme.purpleTint,
                                textColor: UITheme.purpleShadow,
                                fontSize: 11,
                                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (it.imported) ...[
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: IconButton(
                      key: Key('song_picker_delete_${it.id}'),
                      tooltip: 'Delete imported song',
                      padding: EdgeInsets.zero,
                      icon: const NavIconWidget('close', size: 18, color: UITheme.redShadow),
                      onPressed: () => _delete(it),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                isSel
                    ? StorybookButton(
                        label: widget.mode == SongPickerMode.world ? 'Selected' : 'Playing',
                        onPressed: () => _select(it.id),
                        fillColor: actColor,
                        fontSize: smallMob ? 14 : 13,
                        radius: 12,
                        height: smallMob ? 48 : 42,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      )
                    : StorybookSoftButton(
                        label: it.actionVerb,
                        onPressed: () => _select(it.id),
                        tintBg: Color.lerp(actColor, UITheme.bgSurface, 0.84)!,
                        textColor: UITheme.darken(actColor, 0.22),
                        fontSize: smallMob ? 15 : 13,
                        radius: 12,
                        height: smallMob ? 48 : 42,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
