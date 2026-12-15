var maxChannels = 256;
trace("Initializing FMOD: ", fmod_init(maxChannels));
fmod_set_num_listeners(1);
var plat = "Desktop";
var banks = [string_concat("sound/", plat, "/Master.bank"), string_concat("sound/", plat, "/music.bank"), string_concat("sound/", plat, "/sfx.bank"), string_concat("sound/", plat, "/Master.strings.bank")];
trace("Loading banks! Platform -> ", plat);
for (var i = 0; i < array_length(banks); i++)
{
	var b = working_directory + banks[i];
	trace("Loading bank at: ", b);
	if (fmod_bank_load(b, false))
	{
		trace("Loading bank sample data at: ", b);
		if (!fmod_bank_load_sample_data(b))
		{
			trace("Could not load bank sample data: ", b);
		}
	}
	else
	{
		trace("Could not load bank: ", b);
	}
}
global.sound_map = ds_map_create();
global.steam_api = false;
global.steam_stats_received = false;
global.steam_init_error_logged = false;
global.steam_screenshot_requested = false;
global.screenshotcount = 0;
// Steamworks 3.x reports stats and screenshot requests through callbacks,
// which fire from steam_api_run_callbacks() in obj_fmod's Step event.
steam_userstats_set_callback_user_stats_received(function(_result)
{
	if (_result.result == SteamApiResult.Ok)
	{
		global.steam_stats_received = true;
	}
});
steam_screenshots_set_callback_screenshot_requested(function()
{
	global.steam_screenshot_requested = true;
});
steam_screenshots_hook_screenshots(true);
