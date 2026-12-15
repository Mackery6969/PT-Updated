function scr_player_hurt()
{
	if (sprite_index == spr_hurtjump)
	{
		hsp = xscale * movespeed;
	}
	if (sprite_index == spr_hurt)
	{
		hsp = -xscale * movespeed;
	}
	freefallsmash = 0;
	combo = 0;
	mach2 = 0;
	bounce = false;
	jumpAnim = true;
	if (grounded)
	{
		landAnim = false;
	}
	else
	{
		landAnim = true;
	}
	jumpstop = false;
	crouchAnim = false;
	hit_connected = false;
	hurted = true;
	skateboarding = false;
	alarm[5] = 2;
	alarm[7] = 80;
	if (grounded && vsp > 0)
	{
		movespeed = 0;
		state = states.normal;
	}
	// Only cancel the knockback against an actual wall right next to the player.
	// Checking x + hsp killed it whenever a wall was within 8px, and slopes
	// (which scr_collide walks up) also counted, so knockback toward an uphill
	// slope never moved the player horizontally.
	if (hsp != 0 && scr_solid(x + sign(hsp), y) && !place_meeting(x + sign(hsp), y, obj_slope))
	{
		movespeed = 0;
	}
	image_speed = 0.35;
}
