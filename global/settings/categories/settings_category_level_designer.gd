@tool
class_name SettingsCategoryLevelDesigner
extends SettingsCategory

signal music_changed
signal layout_changed
signal layer_view_changed

const SHUFFLE: String = "Shuffle"
const OFF: String = "Off"

@export var tooltip_delay: SettingsTypeFloat
@export var editor_music: SettingsTypeList
@export var loop_music: SettingsTypeBoolean
@export var player_ghost_length: SettingsTypeFloat
@export var layout: SettingsTypeList
@export var ui_size: SettingsTypeList
@export var layer_view: SettingsTypeList


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var options: PackedStringArray = PackedStringArray([SHUFFLE])
	for track: MusicTrack in MusicDB.get_tracks_in(MusicTrack.Category.EDITOR):
		options.append(track.display_name)
	options.append(OFF)
	editor_music.options = options


func _apply_setting(setting: SettingsType) -> void:
	match setting:
		editor_music, loop_music:
			music_changed.emit()
		layout, ui_size:
			layout_changed.emit()
		layer_view:
			layer_view_changed.emit()
		_:
			super(setting)


func is_tooltip_enabled() -> bool:
	return tooltip_delay.current_value < tooltip_delay.maximum


func get_editor_tracks() -> Array[MusicTrack]:
	var tracks: Array[MusicTrack] = MusicDB.get_tracks_in(MusicTrack.Category.EDITOR)
	match editor_music.option():
		SHUFFLE:
			return tracks
		OFF:
			return []
	
	var picked: Array[MusicTrack] = []
	picked.assign(tracks.filter(
			func(track: MusicTrack) -> bool:
				return track.display_name == editor_music.option()
	))
	return picked
