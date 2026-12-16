@tool
extends EditorPlugin
# Adds the Nearby plugin AAR and Google's Nearby library to Android exports.
# Only for Gradle builds (the AAR can't go into a plain template APK); without
# it the game simply offers Wi-Fi rooms only.

var _exp: EditorExportPlugin


func _enter_tree() -> void:
	_exp = NearbyExport.new()
	add_export_plugin(_exp)


func _exit_tree() -> void:
	remove_export_plugin(_exp)
	_exp = null


class NearbyExport extends EditorExportPlugin:
	const AAR := "res://addons/wildmap_nearby/bin/WildmapNearby-release.aar"

	func _get_name() -> String:
		return "WildmapNearby"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _on() -> bool:
		return bool(get_option("gradle_build/use_gradle_build")) and FileAccess.file_exists(AAR)

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["wildmap_nearby/bin/WildmapNearby-release.aar"]) if _on() else PackedStringArray()

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["com.google.android.gms:play-services-nearby:19.3.0"]) if _on() else PackedStringArray()
