steam_api_run_callbacks();
if (!global.steam_api)
{
	if (steam_api_is_initialized())
	{
		if (global.steam_stats_received)
		{
			global.steam_api = true;
		}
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
