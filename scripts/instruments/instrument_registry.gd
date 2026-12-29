class_name InstrumentRegistry
extends RefCounted

# Central plugin registry for all Mulingo InstrumentModules.
#
# Adding a new instrument to Mulingo:
#   1. Create `scripts/instruments/<id>_module.gd` extending `InstrumentModule`.
#   2. Add its path to `BUILTIN_MODULE_PATHS` below (or call `register_module()` at runtime!).
#
# Every screen, audio synth, mic coach, curriculum, songbook, duet, sprint, icon, and
# Firebase v2 save automatically discovers all registered instruments from this registry.

const BUILTIN_MODULE_PATHS: Array[String] = [
	"res://scripts/instruments/piano_module.gd",
	"res://scripts/instruments/guitar_module.gd",
	"res://scripts/instruments/ukulele_module.gd",
	"res://scripts/instruments/violin_module.gd",
	"res://scripts/instruments/cello_module.gd",
	"res://scripts/instruments/flute_module.gd",
	"res://scripts/instruments/dizi_module.gd",
	"res://scripts/instruments/trumpet_module.gd",
	"res://scripts/instruments/voice_module.gd",
]

static var _initialized: bool = false
static var _modules: Dictionary = {} # instrument_id -> InstrumentModule
static var _order: Array[String] = []
static var _by_timbre: Dictionary = {} # timbre_id -> InstrumentModule
static var _fallback_module: InstrumentModule = null


static func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_modules.clear()
	_order.clear()
	_by_timbre.clear()

	for path in BUILTIN_MODULE_PATHS:
		if not ResourceLoader.exists(path):
			continue
		var scr: Variant = load(path)
		if scr is Script:
			var inst: Variant = (scr as Script).new()
			if inst is InstrumentModule:
				_register_internal(inst as InstrumentModule, -1)


static func _register_internal(module: InstrumentModule, insert_index: int) -> void:
	if module == null:
		return
	var iid: String = module.get_id().strip_edges()
	if iid.is_empty():
		return
	var existed: bool = _modules.has(iid)
	if existed:
		var old_mod: InstrumentModule = _modules[iid] as InstrumentModule
		if old_mod != null and _by_timbre.get(old_mod.get_timbre()) == old_mod:
			_by_timbre.erase(old_mod.get_timbre())
	_modules[iid] = module
	var timbre_id: String = module.get_timbre().strip_edges()
	if not timbre_id.is_empty():
		_by_timbre[timbre_id] = module
	if not existed:
		if insert_index >= 0 and insert_index < _order.size():
			_order.insert(insert_index, iid)
		else:
			_order.append(iid)


static func register_module(module: InstrumentModule, insert_index: int = -1) -> void:
	_ensure_initialized()
	_register_internal(module, insert_index)


static func unregister_module(instrument_id: String) -> bool:
	_ensure_initialized()
	if not _modules.has(instrument_id):
		return false
	var old: InstrumentModule = _modules[instrument_id] as InstrumentModule
	_modules.erase(instrument_id)
	_order.erase(instrument_id)
	if old != null and _by_timbre.get(old.get_timbre()) == old:
		var old_timbre: String = old.get_timbre()
		_by_timbre.erase(old_timbre)
		for iid in _order:
			var other: InstrumentModule = _modules[iid] as InstrumentModule
			if other != null and other.get_timbre() == old_timbre:
				_by_timbre[old_timbre] = other
				break
	return true


static func reset_defaults() -> void:
	_initialized = false
	_modules.clear()
	_order.clear()
	_by_timbre.clear()
	_ensure_initialized()


static func get_all_ids() -> Array[String]:
	_ensure_initialized()
	var out: Array[String] = []
	for iid in _order:
		out.append(iid)
	return out


static func get_all_modules() -> Array[InstrumentModule]:
	_ensure_initialized()
	var out: Array[InstrumentModule] = []
	for iid in _order:
		if _modules.has(iid):
			out.append(_modules[iid] as InstrumentModule)
	return out


static func has_module(instrument_id: String) -> bool:
	_ensure_initialized()
	return _modules.has(instrument_id)


static func get_module_or_null(instrument_id: String) -> InstrumentModule:
	_ensure_initialized()
	if _modules.has(instrument_id):
		return _modules[instrument_id] as InstrumentModule
	return null


static func get_module(instrument_id: String) -> InstrumentModule:
	_ensure_initialized()
	if _modules.has(instrument_id):
		return _modules[instrument_id] as InstrumentModule
	if _modules.has("piano"):
		return _modules["piano"] as InstrumentModule
	if not _order.is_empty():
		return _modules[_order[0]] as InstrumentModule
	if _fallback_module == null:
		_fallback_module = InstrumentModule.new()
	return _fallback_module


static func get_module_by_timbre(timbre: String) -> InstrumentModule:
	_ensure_initialized()
	if _by_timbre.has(timbre):
		return _by_timbre[timbre] as InstrumentModule
	return null


static func get_instruments_map() -> Dictionary:
	_ensure_initialized()
	var out: Dictionary = {}
	for iid in _order:
		var mod: InstrumentModule = _modules[iid] as InstrumentModule
		out[iid] = mod.get_metadata()
	return out


static func get_all_badge_definitions() -> Dictionary:
	_ensure_initialized()
	var out: Dictionary = {}
	for iid in _order:
		var mod: InstrumentModule = _modules[iid] as InstrumentModule
		var defs: Dictionary = mod.get_badge_definitions()
		for bid in defs.keys():
			out[str(bid)] = defs[bid]
	return out


static func find_module_for_generator(gen_id: String) -> InstrumentModule:
	_ensure_initialized()
	for iid in _order:
		var mod: InstrumentModule = _modules[iid] as InstrumentModule
		if mod.get_supported_generators().has(gen_id):
			return mod
	return null
