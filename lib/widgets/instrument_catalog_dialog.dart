import 'package:flutter/material.dart';

import '../core/ui_theme.dart';
import '../instruments/instrument_module.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../state/app_state.dart';
import 'instrument_icon_widget.dart';
import 'nav_icon_widget.dart';

enum InstrumentCatalogMode {
  /// Turn instruments ON or OFF for the active learner profile.
  manage,

  /// Choose a single instrument from the full searchable/categorized catalog.
  pickSingle,
}

/// Scalable, searchable, family-filtered Instrument Catalog dialog.
///
/// Uses a virtualized [ListView.separated] + dynamically derived family filters
/// from [InstrumentRegistry.getFamilies] so it remains fast and uncluttered
/// whether Mulingo has 10 instruments or 100+ community modules.
class InstrumentCatalogDialog extends StatefulWidget {
  const InstrumentCatalogDialog({
    super.key,
    this.mode = InstrumentCatalogMode.manage,
    this.selectedId,
    this.title,
    this.subtitle,
  });

  final InstrumentCatalogMode mode;
  final String? selectedId;
  final String? title;
  final String? subtitle;

  /// Opens the ON/OFF "My Instruments" catalog manager.
  static Future<void> showManage(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => const InstrumentCatalogDialog(mode: InstrumentCatalogMode.manage),
    );
  }

  /// Opens the searchable full-catalog picker and returns the chosen instrument ID.
  static Future<String?> showPicker(
    BuildContext context, {
    String? selectedId,
    String title = 'Choose Instrument',
    String subtitle = 'Search or filter by family to pick any instrument.',
  }) {
    return showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => InstrumentCatalogDialog(
        mode: InstrumentCatalogMode.pickSingle,
        selectedId: selectedId,
        title: title,
        subtitle: subtitle,
      ),
    );
  }

  @override
  State<InstrumentCatalogDialog> createState() => _InstrumentCatalogDialogState();
}

class _InstrumentCatalogDialogState extends State<InstrumentCatalogDialog> {
  static const String _famAll = 'all';
  static const String _famEnabled = '__enabled__';

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _familyFilter = _famAll;
  String _guardMsg = '';

  bool get _isManage => widget.mode == InstrumentCatalogMode.manage;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<InstrumentModule> _filteredModules(
    List<InstrumentModule> all,
    Set<String> enabledSet,
  ) {
    final q = _query.trim().toLowerCase();
    return [
      for (final mod in all)
        if (_matchesFamily(mod, enabledSet) && _matchesQuery(mod, q)) mod,
    ];
  }

  bool _matchesFamily(InstrumentModule mod, Set<String> enabledSet) {
    if (_familyFilter == _famAll) return true;
    if (_familyFilter == _famEnabled) return enabledSet.contains(mod.id);
    return mod.familyId == _familyFilter;
  }

  bool _matchesQuery(InstrumentModule mod, String q) {
    if (q.isEmpty) return true;
    return mod.displayName.toLowerCase().contains(q) ||
        mod.tagline.toLowerCase().contains(q) ||
        mod.familyLabel.toLowerCase().contains(q) ||
        mod.id.toLowerCase().contains(q);
  }

  void _onToggle(InstrumentModule mod, bool next) {
    final ok = AppState.instance.setInstrumentEnabled(mod.id, next);
    if (!ok) {
      AudioEngine.instance.playSfx('wrong');
      setState(() {
        _guardMsg = 'Keep at least 1 instrument turned on so you always have a learning path!';
      });
      return;
    }
    if (_guardMsg.isNotEmpty) setState(() => _guardMsg = '');
    if (next) {
      AudioEngine.instance.playNote(60, duration: 0.42, timbre: mod.timbre, volume: 0.72);
    } else {
      AudioEngine.instance.playSfx('tap');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final compact = mq.size.width < 520.0;

    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final app = AppState.instance;
        final all = InstrumentRegistry.getAllModules();
        final families = InstrumentRegistry.getFamilies();
        final enabled = app.enabledInstruments;
        final enabledSet = enabled.toSet();
        final activeId = app.activeInstrument;
        final filtered = _filteredModules(all, enabledSet);

        final titleText = widget.title ?? (_isManage ? 'My Instruments' : 'Choose Instrument');
        final subtitleText = widget.subtitle ??
            (_isManage
                ? 'Turn on the instruments you want to learn. Hidden ones keep all your XP & stars.'
                : 'Search or filter by instrument family.');

        return Dialog(
          key: const Key('inst_catalog_dialog'),
          backgroundColor: UITheme.bgSurface,
          insetPadding: EdgeInsets.symmetric(horizontal: compact ? 10 : 20, vertical: compact ? 16 : 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: UITheme.borderSoft, width: 1.5),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 680,
              maxHeight: (mq.size.height * 0.86).clamp(360.0, 720.0),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(compact ? 14 : 20, compact ? 14 : 18, compact ? 14 : 20, compact ? 12 : 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(titleText, style: UITheme.displayStyle(size: compact ? 19 : 21)),
                            if (_isManage)
                              StorybookPill(
                                key: const Key('inst_catalog_count_pill'),
                                text: '${enabled.length} / ${all.length} active',
                                backgroundColor: UITheme.skyTint,
                                textColor: UITheme.blueShadow,
                                fontSize: 12,
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('inst_catalog_close'),
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const NavIconWidget('close', size: 18, color: UITheme.textMuted),
                      ),
                    ],
                  ),
                  Text(
                    subtitleText,
                    style: UITheme.bodyStyle(size: compact ? 12.5 : 13, color: UITheme.textMuted),
                  ),
                  const SizedBox(height: 10),
                  // Search input
                  TextField(
                    key: const Key('inst_catalog_search'),
                    controller: _searchCtrl,
                    style: UITheme.bodyStyle(size: 14),
                    decoration: InputDecoration(
                      isDense: true,
                      fillColor: UITheme.bgSubtle,
                      hintText: 'Search instruments or families (e.g. piano, strings, flute)...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20, color: UITheme.textMuted),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              key: const Key('inst_catalog_search_clear'),
                              icon: const Icon(Icons.close_rounded, size: 18, color: UITheme.textMuted),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 8),
                  // Dynamic family filter chips (horizontal scroll -> scales to any number of families!)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _familyChip(
                          id: _famAll,
                          label: 'All (${all.length})',
                          active: _familyFilter == _famAll,
                        ),
                        if (_isManage) ...[
                          const SizedBox(width: 6),
                          _familyChip(
                            id: _famEnabled,
                            label: 'My Active (${enabled.length})',
                            active: _familyFilter == _famEnabled,
                            accent: UITheme.green,
                          ),
                        ],
                        for (final fam in families) ...[
                          const SizedBox(width: 6),
                          _familyChip(
                            id: fam.id,
                            label: fam.label,
                            active: _familyFilter == fam.id,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_guardMsg.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      key: const Key('inst_catalog_guard_msg'),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: UITheme.goldTint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: UITheme.yellow, width: 1.1),
                      ),
                      child: Text(
                        _guardMsg,
                        style: UITheme.bodyBoldStyle(size: 12.5, color: UITheme.orangeShadow),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  // Virtualized list of matching instrument modules
                  Flexible(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'No instruments match "$_query".',
                                    key: const Key('inst_catalog_empty'),
                                    style: UITheme.bodyStyle(size: 14, color: UITheme.textMuted),
                                  ),
                                  if (_familyFilter != _famAll) ...[
                                    const SizedBox(height: 8),
                                    StorybookSoftButton(
                                      key: const Key('inst_catalog_clear_fam'),
                                      label: 'Search Across All Families',
                                      tintBg: UITheme.skyTint,
                                      textColor: UITheme.blueShadow,
                                      fontSize: 13,
                                      height: 36,
                                      onPressed: () => setState(() => _familyFilter = _famAll),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            key: const Key('inst_catalog_list'),
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final mod = filtered[idx];
                              final isEnabled = enabledSet.contains(mod.id);
                              final isCurrent = _isManage
                                  ? mod.id == activeId
                                  : mod.id == (widget.selectedId ?? activeId);
                              return _buildRow(
                                mod: mod,
                                enabled: isEnabled,
                                isCurrent: isCurrent,
                                compact: compact,
                                masteryPct: ((app.getInstrumentMastery(mod.id)['percent'] as num?)?.toDouble() ?? 0.0)
                                    .round(),
                              );
                            },
                          ),
                  ),
                  if (_isManage) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (enabled.length < all.length)
                          StorybookSoftButton(
                            key: const Key('inst_catalog_enable_all'),
                            label: 'Enable All (${all.length})',
                            tintBg: UITheme.bgSubtle,
                            textColor: UITheme.textDark,
                            fontSize: 13,
                            height: 40,
                            onPressed: () {
                              app.enableAllInstruments();
                              AudioEngine.instance.playSfx('tap');
                              if (_guardMsg.isNotEmpty) setState(() => _guardMsg = '');
                            },
                          )
                        else
                          StorybookSoftButton(
                            key: const Key('inst_catalog_only_current'),
                            label: 'Focus on Current Only',
                            tintBg: UITheme.bgSubtle,
                            textColor: UITheme.textMuted,
                            fontSize: 13,
                            height: 40,
                            onPressed: () {
                              app.setEnabledInstruments([activeId]);
                              AudioEngine.instance.playSfx('tap');
                            },
                          ),
                        StorybookButton(
                          key: const Key('inst_catalog_done'),
                          label: 'Done',
                          fillColor: UITheme.green,
                          shadowColor: UITheme.greenShadow,
                          fontSize: 14,
                          height: 42,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _familyChip({
    required String id,
    required String label,
    required bool active,
    Color accent = UITheme.blue,
  }) {
    final keyId = id == _famEnabled ? 'enabled' : id;
    return GestureDetector(
      key: Key('inst_catalog_fam_$keyId'),
      onTap: () => setState(() => _familyFilter = id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? accent : UITheme.bgSubtle,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? accent : UITheme.borderHairline,
            width: 1.1,
          ),
        ),
        child: Text(
          label,
          style: UITheme.bodyBoldStyle(
            size: 12.5,
            color: active ? Colors.white : UITheme.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildRow({
    required InstrumentModule mod,
    required bool enabled,
    required bool isCurrent,
    required bool compact,
    required int masteryPct,
  }) {
    final tintedBg = (enabled && _isManage) || (!_isManage && isCurrent)
        ? UITheme.tintSurface(mod.color, 0.90)
        : UITheme.bgCard;
    final borderCol = isCurrent
        ? mod.color
        : (enabled && _isManage
            ? Color.lerp(mod.color, UITheme.borderHairline, 0.55)!
            : UITheme.borderHairline);

    return StorybookCard(
      key: Key('inst_catalog_row_${mod.id}'),
      onTap: _isManage
          ? () => _onToggle(mod, !enabled)
          : () {
              AudioEngine.instance.playNote(60, duration: 0.42, timbre: mod.timbre, volume: 0.72);
              Navigator.of(context).pop(mod.id);
            },
      color: tintedBg,
      borderColor: borderCol,
      borderWidth: isCurrent ? 1.8 : 1.1,
      radius: 16,
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: 10),
      elevated: isCurrent,
      child: Row(
        children: [
          InstrumentIconWidget(mod.id, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      mod.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UITheme.displayStyle(
                        size: 15,
                        color: isCurrent ? UITheme.darken(mod.color, 0.2) : UITheme.textDark,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: UITheme.bgSubtle,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        mod.familyLabel,
                        style: UITheme.bodyBoldStyle(size: 10.5, color: UITheme.textMuted),
                      ),
                    ),
                    if (masteryPct > 0)
                      Text(
                        '$masteryPct%',
                        style: UITheme.bodyBoldStyle(size: 11, color: UITheme.greenShadow),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  mod.tagline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.bodyStyle(size: 11.5, color: UITheme.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (_isManage)
            Switch.adaptive(
              key: Key('inst_catalog_toggle_${mod.id}'),
              value: enabled,
              activeTrackColor: mod.color,
              onChanged: (v) => _onToggle(mod, v),
            )
          else if (isCurrent)
            const NavIconWidget('check', size: 18, color: UITheme.green),
        ],
      ),
    );
  }
}
