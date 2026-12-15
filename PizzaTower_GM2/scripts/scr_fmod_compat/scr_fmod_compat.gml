/*
	fmod_gms compatibility layer for YoYo Games' FMOD extension (GMEXT-FMOD).

	Pizza Tower originally shipped its own wrapper DLL (fmod-gamemaker.dll, the
	"fmod_gms" extension). The game calls its fmod_* functions in well over a
	thousand places, so instead of rewriting every call site, this script
	re-implements that same API on top of YoYo's fmod_studio_* functions.

	The behaviour mirrors the original DLL:
	- Event instances are referred to by small integer ids (starting at 1), not by
	  raw FMOD handles. A failed create returns -4 (noone), and any call with an
	  unknown id does nothing and returns 0, exactly like fmod_gms did.
	- Event descriptions and banks are cached by path.
	- One-shot events are kept in a list until they stop, so
	  fmod_event_instance_set_paused_all() can pause them too, and they are
	  released from fmod_update() once they have stopped.
	- 3D positions are (x, y, 0), with forward = (0, 0, 1) and up = (0, 1, 0).
	- fmod_event_instance_is_playing() is true only while PLAYING or STARTING.
	- Parameter getters return the parameter's final value.
*/

#macro FMOD_COMPAT_FAIL -4

global.__fmod_compat_events = ds_map_create();     // event path -> event description ref
global.__fmod_compat_banks = ds_map_create();      // bank path -> bank ref
global.__fmod_compat_instances = ds_map_create();  // instance id -> event instance ref
global.__fmod_compat_oneshots = ds_list_create();  // event instance refs of live one-shots
global.__fmod_compat_next_id = 1;

function __fmod_compat_ok()
{
	return fmod_last_result() == FMOD_RESULT.OK;
}

/// Sets the shared 3D attribute struct to (x, y, 0) and returns it.
function __fmod_compat_attributes(_x, _y)
{
	static _attr = undefined;
	if (is_undefined(_attr))
	{
		_attr = new Fmod3DAttributes();
		_attr.forward.z = 1;
		_attr.up.y = 1;
	}
	_attr.position.x = _x;
	_attr.position.y = _y;
	return _attr;
}

/// Returns the FMOD event instance ref for an id, or undefined if the id is unknown.
function __fmod_compat_instance(_id)
{
	if (!is_real(_id) && !is_int64(_id))
		return undefined;
	return global.__fmod_compat_instances[? round(_id)];
}

/// Returns the cached event description for a path, loading it on first use (0 on failure).
function fmod_event_load(_path)
{
	var _desc = global.__fmod_compat_events[? _path];
	if (!is_undefined(_desc))
		return _desc;
	_desc = fmod_studio_system_get_event(_path);
	if (!__fmod_compat_ok() || _desc == 0)
		return 0;
	global.__fmod_compat_events[? _path] = _desc;
	return _desc;
}

#region System

function fmod_init(_max_channels)
{
	fmod_studio_system_create();
	if (!__fmod_compat_ok())
		return 0;
	// Same flags fmod_gms used: Studio live update, core profiling.
	fmod_studio_system_init(_max_channels, FMOD_STUDIO_INIT.LIVEUPDATE, FMOD_INIT.PROFILE_ENABLE);
	if (!__fmod_compat_ok())
		return 0;
	return 1;
}

function fmod_destroy()
{
	fmod_studio_system_unload_all();
	fmod_studio_system_release();
	ds_map_clear(global.__fmod_compat_events);
	ds_map_clear(global.__fmod_compat_banks);
	ds_map_clear(global.__fmod_compat_instances);
	ds_list_clear(global.__fmod_compat_oneshots);
	return 1;
}

function fmod_update()
{
	fmod_studio_system_update();
	if (!__fmod_compat_ok())
		return 0;

	// Release one-shots that have finished (STOPPED or STOPPING), like fmod_gms did.
	var _list = global.__fmod_compat_oneshots;
	for (var i = ds_list_size(_list) - 1; i >= 0; i--)
	{
		var _inst = _list[| i];
		var _state = fmod_studio_event_instance_get_playback_state(_inst);
		if (!__fmod_compat_ok())
			continue;
		if (_state == FMOD_STUDIO_PLAYBACK_STATE.STOPPED || _state == FMOD_STUDIO_PLAYBACK_STATE.STOPPING)
		{
			fmod_studio_event_instance_release(_inst);
			ds_list_delete(_list, i);
		}
	}
	return 1;
}

function fmod_set_num_listeners(_num)
{
	fmod_studio_system_set_num_listeners(_num);
	return 1;
}

function fmod_set_listener_attributes(_index, _x, _y)
{
	fmod_studio_system_set_listener_attributes(_index, __fmod_compat_attributes(_x, _y));
	return 1;
}

function fmod_set_parameter(_name, _value, _ignore_seek_speed)
{
	fmod_studio_system_set_parameter_by_name(_name, _value, _ignore_seek_speed);
	return __fmod_compat_ok();
}

function fmod_get_parameter(_name)
{
	var _param = fmod_studio_system_get_parameter_by_name(_name);
	if (!__fmod_compat_ok())
		return 0;
	return _param.final_value;
}

#endregion

#region Banks

function fmod_bank_load(_path, _nonblocking)
{
	var _flags = _nonblocking ? FMOD_STUDIO_LOAD_BANK.NONBLOCKING : FMOD_STUDIO_LOAD_BANK.NORMAL;
	var _bank = fmod_studio_system_load_bank_file(_path, _flags);
	if (!__fmod_compat_ok() || _bank == 0)
		return 0;
	global.__fmod_compat_banks[? _path] = _bank;
	return 1;
}

function fmod_bank_load_sample_data(_path)
{
	var _bank = global.__fmod_compat_banks[? _path];
	if (is_undefined(_bank))
		return 0;
	fmod_studio_bank_load_sample_data(_bank);
	return __fmod_compat_ok();
}

#endregion

#region Events

function fmod_event_create_instance(_path)
{
	var _desc = fmod_event_load(_path);
	if (_desc == 0)
		return FMOD_COMPAT_FAIL;
	var _inst = fmod_studio_event_description_create_instance(_desc);
	if (!__fmod_compat_ok() || _inst == 0)
		return FMOD_COMPAT_FAIL;
	var _id = global.__fmod_compat_next_id++;
	global.__fmod_compat_instances[? _id] = _inst;
	return _id;
}

function fmod_event_one_shot(_path)
{
	var _desc = fmod_event_load(_path);
	if (_desc == 0)
		return 0;
	var _inst = fmod_studio_event_description_create_instance(_desc);
	if (!__fmod_compat_ok() || _inst == 0)
		return 0;
	fmod_studio_event_instance_start(_inst);
	ds_list_add(global.__fmod_compat_oneshots, _inst);
	return 1;
}

function fmod_event_one_shot_3d(_path, _x, _y)
{
	var _desc = fmod_event_load(_path);
	if (_desc == 0)
		return 0;
	var _inst = fmod_studio_event_description_create_instance(_desc);
	if (!__fmod_compat_ok() || _inst == 0)
		return 0;
	fmod_studio_event_instance_set_3d_attributes(_inst, __fmod_compat_attributes(_x, _y));
	fmod_studio_event_instance_start(_inst);
	ds_list_add(global.__fmod_compat_oneshots, _inst);
	return 1;
}

/// Length of an event in milliseconds (0 if it can't be found).
function fmod_event_get_length(_path)
{
	var _desc = fmod_event_load(_path);
	if (_desc == 0)
		return 0;
	var _length = fmod_studio_event_description_get_length(_desc);
	if (!__fmod_compat_ok())
		return 0;
	return _length;
}

#endregion

#region Event instances

function fmod_event_instance_play(_id)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	fmod_studio_event_instance_start(_inst);
	return 1;
}

/// _immediate: true stops at once, false lets the event fade out.
function fmod_event_instance_stop(_id, _immediate)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	fmod_studio_event_instance_stop(_inst, _immediate ? FMOD_STUDIO_STOP_MODE.IMMEDIATE : FMOD_STUDIO_STOP_MODE.ALLOWFADEOUT);
	return 1;
}

function fmod_event_instance_release(_id)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	fmod_studio_event_instance_release(_inst);
	ds_map_delete(global.__fmod_compat_instances, round(_id));
	return 1;
}

function fmod_event_instance_set_3d_attributes(_id, _x, _y)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	fmod_studio_event_instance_set_3d_attributes(_inst, __fmod_compat_attributes(_x, _y));
	return 1;
}

function fmod_event_instance_set_parameter(_id, _name, _value, _ignore_seek_speed)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	fmod_studio_event_instance_set_parameter_by_name(_inst, _name, _value, _ignore_seek_speed);
	return 1;
}

function fmod_event_instance_get_parameter(_id, _name)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	var _param = fmod_studio_event_instance_get_parameter_by_name(_inst, _name);
	if (!__fmod_compat_ok())
		return 0;
	return _param.final_value;
}

function fmod_event_instance_set_paused(_id, _paused)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	fmod_studio_event_instance_set_paused(_inst, _paused);
	return 1;
}

function fmod_event_instance_get_paused(_id)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	var _paused = fmod_studio_event_instance_get_paused(_inst);
	if (!__fmod_compat_ok())
		return 0;
	return _paused ? 1 : 0;
}

/// Pauses or resumes every event instance and live one-shot the game has created.
function fmod_event_instance_set_paused_all(_paused)
{
	var _map = global.__fmod_compat_instances;
	var _key = ds_map_find_first(_map);
	while (!is_undefined(_key))
	{
		fmod_studio_event_instance_set_paused(_map[? _key], _paused);
		_key = ds_map_find_next(_map, _key);
	}
	var _list = global.__fmod_compat_oneshots;
	for (var i = 0; i < ds_list_size(_list); i++)
		fmod_studio_event_instance_set_paused(_list[| i], _paused);
	return 1;
}

function fmod_event_instance_is_playing(_id)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	var _state = fmod_studio_event_instance_get_playback_state(_inst);
	if (!__fmod_compat_ok())
		return 0;
	return (_state == FMOD_STUDIO_PLAYBACK_STATE.PLAYING || _state == FMOD_STUDIO_PLAYBACK_STATE.STARTING) ? 1 : 0;
}

/// Timeline position in milliseconds (-4 on failure, like fmod_gms).
function fmod_event_instance_get_timeline_pos(_id)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return FMOD_COMPAT_FAIL;
	var _pos = fmod_studio_event_instance_get_timeline_position(_inst);
	if (!__fmod_compat_ok())
		return FMOD_COMPAT_FAIL;
	return _pos;
}

function fmod_event_instance_set_timeline_pos(_id, _pos)
{
	var _inst = __fmod_compat_instance(_id);
	if (is_undefined(_inst))
		return 0;
	fmod_studio_event_instance_set_timeline_position(_inst, _pos);
	return 1;
}

#endregion
