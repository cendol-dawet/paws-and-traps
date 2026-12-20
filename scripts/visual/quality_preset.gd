class_name QualityPreset
extends RefCounted
## Preset kualitas grafis Zone 3 (docs/RENCANA_ZONE_3.md §7). Static, bukan autoload,
## agar project.godot tidak berubah. Tidak menyentuh fisika maupun driver renderer.
## HIGH = GPU NVIDIA (SDFGI, volumetric fog, SSIL); FALLBACK = selain itu (default aman, mis. Intel Iris Xe).
## Override lewat argumen user: godot ... -- --quality=high | --quality=fallback

enum Preset { HIGH, FALLBACK }

static var _cached: int = -1


static func detect_from_name(adapter: String) -> Preset:
	var a := adapter.to_lower()
	if a.contains("nvidia") or a.contains("geforce") or a.contains("rtx"):
		return Preset.HIGH
	return Preset.FALLBACK


static func detect() -> Preset:
	if _cached >= 0:
		return _cached as Preset
	var p := detect_from_name(RenderingServer.get_video_adapter_name())
	var source := "adapter"
	for arg in OS.get_cmdline_user_args():
		if arg == "--quality=high":
			p = Preset.HIGH
			source = "override"
		elif arg == "--quality=fallback":
			p = Preset.FALLBACK
			source = "override"
	_cached = p
	print("QualityPreset: ", preset_name(p), " (", source, ": ", RenderingServer.get_video_adapter_name(), ")")
	return p


static func preset_name(p: Preset) -> String:
	return "HIGH" if p == Preset.HIGH else "FALLBACK"
