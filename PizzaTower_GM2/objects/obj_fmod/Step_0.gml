steam_api_run_callbacks();
if (!global.steam_api)
{
	if (steam_api_is_initialized())
	{
		// Steam loads the local user's stats at startup. The callback may not
		// reach the game, so also count them as ready once a known
		// achievement can be read (it returns undefined until then).
		if (global.steam_stats_received || !is_undefined(steam_userstats_get_achievement("ACH_ENTRANCE_1")))
		{
			global.steam_api = true;
			trace("Steam API ready");
		}
	}
	else if (!global.steam_init_error_logged)
	{
		global.steam_init_error_logged = true;
		trace("Steam init failed: ", steam_api_last_error());
	}
}
else if (room != Loadiingroom)
{
	if (global.steam_screenshot_requested)
	{
		global.steam_screenshot_requested = false;
		var date = date_current_datetime();
		var name = string_concat("PizzaTower_", global.screenshotcount++, date_get_second(date), date_get_minute(date), date_get_month(date), date_get_year(date), ".png");
		name = string_concat("screenshots/", name);
		trace("Screenshot saved ", name);
		screen_save(name);
		steam_screenshots_add_screenshot_to_library(name, "", window_get_width(), window_get_height());
	}
}
