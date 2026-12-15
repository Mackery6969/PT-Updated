// A thrown baddie (other) flying into this baddie kills it.
var victim = baddieID;
var thrower = other.baddieID;
if (!instance_exists(victim) || !instance_exists(thrower) || victim == thrower)
{
	exit;
}
if (thrower.thrown && thrower.state != states.hit && !thrower.mach3destroy && !victim.thrown && victim.killbyenemy && victim.killbyenemybuffer <= 0 && !victim.invincible && victim.state != states.hit && victim.state != states.grabbed)
{
	fmod_event_one_shot_3d("event:/sfx/pep/punch", x, y);
	if (!victim.important)
	{
		global.combotime = 60;
	}
	var lag = 5;
	if (victim.object_index != obj_tank || victim.hp <= 0)
	{
		victim.hitLag = lag;
		victim.hitX = victim.x;
		victim.hitY = victim.y;
		victim.hp -= 1;
		instance_create(victim.x, victim.y, obj_parryeffect);
		victim.alarm[3] = 3;
		victim.state = states.hit;
		victim.image_xscale = thrower.image_xscale;
		instance_create(x, y, obj_slapstar);
		instance_create(x, y, obj_slapstar);
		instance_create(x, y, obj_slapstar);
		instance_create(x, y, obj_baddiegibs);
		instance_create(x, y, obj_baddiegibs);
		instance_create(x, y, obj_baddiegibs);
		with (obj_camera)
		{
			shake_mag = 3;
			shake_mag_acc = 3 / game_get_speed(gamespeed_fps);
		}
		victim.hitvsp = -8;
		victim.hithsp = -thrower.image_xscale * 15;
		victim.killbyenemybuffer = 10;
		thrower.killbyenemybuffer = 10;
		if (victim.destroyable && (!victim.elite || victim.elitehit <= 0))
		{
			instance_destroy(victim);
		}
	}
}
