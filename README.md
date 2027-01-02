# TFPractice 1.11.3

Aim practice for Project Rediscovered 1.6.6, alone or with a friend: moving bots, a recoil trainer, seven aim scenarios and a small 1v1 room.

## Download and update

**[Download the newest version](../../releases/latest)**: take the `TFPractice-....zip` file under Assets.

To update, close the game and the server, delete the old `TFPractice` folder in `<game folder>\Discovery\Mods`, and copy
in the new one. Do not copy over the old one: leftover files make the game reject the mod. Your settings are kept.
To hear about new versions, choose Watch > Custom > Releases at the top of this page.

There are two versions. `TFPractice-....zip` has the online leaderboard, which is off until you turn it on. `TFPractice-...-offline.zip`
has no leaderboard and no code for one, for everybody who prefers that. `Mods` here is the normal version; `Source/make_offline.py` makes
the other one from it.

## Install

1. Close the game and any running server.
2. Copy `Mods/TFPractice` into `<game folder>\Discovery\Mods\`. Do not change files inside it: the game rejects a changed mod.
3. In the launcher, check that TFPractice is on in the Mods tab.

## Start

1. In the server settings, choose the preset **TFPractice (1 or 2 players)**, keep the server private, and start it.
2. In the game, open the Servers tab and join your own server: `127.0.0.1` with the port the server shows.

The server runs on your own PC and has room for two players. Close it when you are done.

## With a friend

Your friend needs the same version of the game and of TFPractice. Easiest: list the server publicly (the launcher's server settings, or `--public` on the command line), and your friend joins it from the server list. **Anybody can take the second place on a public server**, so make it private again when you want to be alone. If your friend cannot connect, forward the server's port (usually 7777, UDP and TCP) in your router.

- You both move freely: one can train recoil while the other shoots bots. In the arena, the bots split up between you.
- **The settings of whoever was there first count for the bots and for reloading.** Everything else is your own: weapon, recoil trainer, health, sounds and so on.
- You cannot hurt each other outside the 1v1 room.
- Only one of you can be in the scenarios at a time. For the other they say TAKEN.
- Bullet time only works while you are alone, because time is the same for everybody.
- You each keep your own bests, on your own PC.

**The 1v1 room** is behind the hall: go through the door under the F8 sign, or press F8. As soon as both of you are inside, you start at opposite ends, and after 3 seconds the round begins. Whoever is left standing gets a point, and the next round follows. Everybody uses the weapon they chose; if you change it during a round, you get it in the next one. Health is normal and you have to reload, whatever the menu says. F5 clears the score, and you can leave at any time. For ladders, modifiers and loadouts there are the TFDuels and TFMGE mods.

## Optional: your own sights (TFDuelsSights)

You can pick sights at the loadout station without this mod. This one brings the ones from your account: without it you only see them on the class you last selected in the game. With it, every gun gets the sights, skins and charms from your own contestant of that class. A sight you picked at the station goes first.

1. Close the game and the server, and copy `Optional/TFDuelsSights` into `<game folder>\Discovery\Mods\`.
2. **Before you start the server**, press **Trust** for TFDuelsSights in the launcher's Mods tab. The server does not start while the mod is on but not trusted.

A trusted mod can do anything your user account can do. It needs this because contestants are account data. Read its one short script first: `Script/TFDuelsSights.as`. TFPractice works without it.

## Keys

| Key | What it does |
|---|---|
| F4 | Menu: all options, and the gun |
| F2 | Go to the bots |
| F3 | Go to the recoil lane |
| F7 | Go to the scenarios; there, the next scenario |
| F8 | Go to the 1v1 room (only with a second player) |
| F5 | Clear the numbers (bots), start over (scenarios), clear the score (1v1 room) |
| F6 | Next gun (recoil trainer and scenarios) |

## The range

Everything is in one place and always loaded, so you can walk everywhere. You start in the hall. Straight ahead is the recoil lane, 135 m long, with the distance to the wall written on the floor, the walls and the gates. The opening on the right leads to the bots' arena, 64 by 48 m. F2 and F3 take you there from anywhere. The door in the other wall of the hall leads to the 1v1 room. The scenarios have a hall of their own, which you reach with F7 or the menu. A panel in the first hall says what the TFDuels and TFMGE servers cost.

## Loadout station

The screen under the LOADOUT sign in the hall opens the game's own loadout menu. Pick a weapon, its sight, an ability and gadgets, and close the menu: you get everything at once, on the spot. **OPEN** under WEAPON in the F4 menu does the same from the hall, the arena or the recoil lane.

- The range remembers one loadout for each class and the sight of every weapon, also the next time you play.
- Choosing another weapon under WEAPON keeps the gadgets and the ability of that class.
- In the scenarios and in the 1v1 room you keep your sights, but there are no gadgets. In the scenarios there are no abilities either.
- Nothing you pick here changes the loadouts of your account.
- A few weapons from special events are in the game's menu but not in the range. If you pick one, you keep the weapon you had.

## Moving bots

Styles: strafing, dashing, jump pads and simple. Simple bots just walk in long, straight lines, without quick strafes or jumps. Turn on any combination; with more than one, each bot switches between them every few seconds. Only Light bots can dash, so with dashing on at least half of the bots are Light. Strafing and dashing bots also jump where a player would, for example at the end of a dash. You can also set their speed, number, distance, crouching, class and health (including unlimited), and give yourself unlimited health. Reloading can be off, normal, or custom: you set the time yourself, from 0.10 to 5 seconds, and the animation plays at the matching speed. The bow keeps its own time. **Commentators** under YOU mutes the voices that talk about your kills.

**Headshots only**: with this on, bullets, arrows and shotgun pellets only hurt the bots if they hit the head. Melee weapons, fire and explosions cannot make headshots in the game, so they hurt as always. Hits on the body still count in your accuracy. It is off at first, and it does not change the 1v1 room.

**Sky fight**: with this on, you are thrown up in a random direction every time you land, for as long as you are in the arena with the bots. TFDuels has a round modifier of the same name. If two of you are here, each decides for themselves. F2, F3 and F7 take you out of it as always. It is off at first.

**Tilted pads**: four pairs of tilted jump pads across the arena, each with a bot that jumps back and forth between them: a Light, a Medium, a Heavy, and a mega pair that is almost twice as long, with a bot of a random class. The nearer the pair, the flatter and quicker the flight. The pads throw as hard as in the real game. They are only there while the style JUMP PADS is on, and each pair can be turned off in the menu. These bots do not count towards the number of bots, but your hits on them do count.

Every weapon of the game is under WEAPON in the menu, melee and the H+ Infuser too. The H+ Infuser has nothing to reload: after 20 shots it is empty, and one second after your last shot it is full again (in the real game that takes 14 seconds). With Reloading on NEVER it does not run out. With a melee weapon the bots stay close, unless Distance is on MEDIUM or FAR. Each swing counts as one shot in your accuracy.

## Walking while aiming

Rediscovered 1.6.6 does not slow you down while you aim with most of the guns: the server never learns that you are aiming. TFPractice fixes that, so every gun with an aim button walks at the speed of its class: Light 2.5 m/s, Medium 2.0 m/s, Heavy 1.8 m/s and 1.38 m/s with the M134. The Heavy values are those of the real game since update 12.7.0; Rediscovered still has 1.5 m/s. Only this range changes; other modes stay as they are.

## Recoil trainer

A panel on the right of the screen shows how much of the recoil you controlled in percent, your best, your average miss, and a drawing:

- **Yellow dots**: the way your aim has to move to hold the crosshair still. One dot per shot. The game takes back part of the sideways recoil when you pull against it, so the dots go less far to the side than the recoil itself.
- **White dots**: where your aim really was at each shot. The bigger one follows it live while you fire.
- **Red dot (pace)**: waits at the start, leaves with your first shot, and runs along the yellow dots as fast as the gun fires. Follow it with your aim. Turn it on or off with Moving dot in the menu.

**Strafing changes the pattern.** When you move sideways, you have to turn to stay on the target, and the game takes that movement off the recoil to the other side. Players call this recoil smoothing. The yellow dots follow it live: strafe left or right and the drawing bends with you. What you have already fired keeps the speed it was fired at.

**Target** in the menu chooses what you aim at:

- **Red dot**: one dot on the wall. Hitting it plays the headshot sound.
- **Bot head**: a bot that stands still in front of the wall and never dies. Aim at its head. The panel works the same way. The game gives controllers aim assist on it, as on any enemy, if aim assist is on in the game's settings.

**Bullet time** slows the game down to 75%, 50% or 25% while you fire in the lane, so you can feel every kick. Time runs normally again when you stop. With a mouse, pull as far as always, you just have more time for it. With a controller, tilt the stick as far as always.

With the red dot: the game draws a sight's dot slightly above where bullets really go (about 10 cm at 30 m), so while you aim down sights, a bullet that lands that much too low still counts. Walk to any distance, or choose in the menu where F3 puts you, from 5 to 125 m. Beyond 50 m the dot grows so you can still see it.

The last spray stays on the panel, also while you reload, until you click or fire again. Your control turns yellow when a spray was your best. Shotguns, bows and other guns without a recoil pattern show no panel.

## Scenarios

Seven scenarios, built after the KovaaK's scenarios of the same names. All credit for the ideas goes to their makers:

- HighGroundTrack, PadTrack, UnderTrack and ControlSwitch (- THE FINALS): **wa11p1per** and **M1dnightWerewolf**
- WiggleStrafes: **thundah**
- gp close long strafes: **sini**, **razaplaza** and **mrg**
- Air CELESTIAL: **patys**, **Whisper**, **DeA** and **Tammas**

What they are like here:

- **HighGroundTrack**: you stand on a balcony. A Heavy comes at you from far away, changes sides and passes below you, as fast as a Heavy sprints in the real game. (In KovaaK's it is faster.) The head counts double. Your best from before 1.9.3 starts over, because the bot was much faster then.
- **PadTrack**: you stand in the middle. A bot of the Medium class jumps over you again and again, steering left and right in the air. It flies just like somebody who sprints onto a jump pad in the real game: about 16 m high, 19 m far, 2.5 seconds. (In KovaaK's it is a ball with other speeds.) The whole floor works as a pad.
- **UnderTrack**: you fly from jump pad to jump pad, and a bot strafes on the ground below. The head counts three times. Misses cost points: the score is multiplied by the square root of your accuracy. Being in the air does not make your gun less accurate here: it shoots as if you stood on the ground.
- **ControlSwitch**: five Heavies strafe in the air in front of you, as fast as a Heavy sprints in the real game. Hit one for 0.7 seconds and it moves somewhere else. The head counts double.
- **WiggleStrafes**: a Medium right in front of you strafes left and right, quickly and unevenly.
- **gp close long strafes**: a Medium takes long strafes around you, very close. This is the only one where you can walk.
- **Air CELESTIAL**: you stand in the air, with nothing under you that could hide a bot. Nine bots with jetpacks fly around below and beside you, one after the other and always in the same order: slow ones, fast ones and at the end the fastest. Each needs 8 seconds on target, the last one 7. The run ends when all nine are down, and your points are what is left of 1000 seconds, as in KovaaK's. (Up to 1.10.2 it was 60 seconds with endless bots, so your best starts over.)

Hold fire to start. A run takes 60 seconds, except in Air CELESTIAL. You get 100 points per second while you hold fire with the crosshair on the target; damage does not matter, so every automatic gun can score the same. Ammo never runs out. **Recoil** under SCENARIOS in the menu is off at first, as in KovaaK's. Your best score is kept for each scenario, weapon and input (mouse or controller), separately with and without recoil. Bests from before 1.10.2 still count as your best of all weapons. **Speed** in the same place makes everything in the scenarios slower or faster: 50%, 75%, 100%, 125% or 150%. The paths and jumps stay the same, they only take more or less time. **Only runs at 100% are saved** as your best.

The **high score bar** at the top of the screen shows during a run whether you are on the way to a new best:

- **The bar** fills up with your points, and its end is the high score. The **red mark** is where the high score was at this time. The bar is yellow while you are ahead of the mark and white while you are behind.
- **Left**: your pace, the points you end up with if you go on like this. **Middle**: how far you are ahead or behind. **Right**: the high score.
- In Air CELESTIAL the bar shows the bots, and the number in the middle is seconds.

The high score is your own best with the same weapon and input. Only final scores are kept, so the mark moves evenly, as if the high score had been made at one steady speed. The bar is only there at 100% speed, and **High score bar** under SCENARIOS in the menu turns it off.

After a run a screen comes up:

- **Pace**: your points over the time in yellow, the high score you raced against in red, and in white how much of your fire was on the target up to then. In Air CELESTIAL yellow is the number of bots down.
- **Score**: how the points came together. Seconds on the body and on the head, each times what a second is worth, and in UnderTrack what the misses cost you. Below it how long you held fire, how much of that was on the target and on the head, and how many bots you shot down.
- **PLAY AGAIN** (F5), **NEXT SCENARIO** (F7) or **MENU** (F4). With a controller: the bottom button plays again, the top one goes to the next scenario. The next run only starts once you hold fire again.

In ControlSwitch, gp close long strafes and Air CELESTIAL the health bar of a bot shows how much more it takes until it is down. The bots of the other scenarios cannot be shot down, so theirs stays full.

The scores are not meant to be compared with those in KovaaK's: the bots have other bodies and the game has its own field of view.

## Online leaderboard

For each scenario there is a list without recoil and one with it, and both can be narrowed down to one weapon and to mouse or controller. A run in which you used both only counts under all inputs. Runs from before 1.10.2 only count under all weapons and all inputs. Air CELESTIAL starts over with 1.11.0, because its points mean something else now. The lists are in the menu and on https://duels.froggychair.org. **It is off until you turn it on**: F4 > LEADERBOARD > Take part. While it is off, the mod sends nothing and asks for nothing.

While it is on:

- After every finished run, the mod sends your name in the game, your points, the scenario, your weapon, whether you used mouse or controller, how long you held fire, were on the target and were on the head, and a random number that marks your entries as yours. Your name, points, weapon and input are public.
- After a run that does not count, and when you open the page in the menu, it only asks for the list. That sends the random number too, to find your place.
- Only runs at 100% speed are sent, and only in your own range: if you join a friend's server, your runs there are not sent.
- Only your best run per list counts. The screen after a run and the menu show the ten best and your place, the website the 50 best.
- If the leaderboard cannot be reached, everything else works as before.

**Race a player**: click somebody in the list in the menu, and the high score bar races against their score instead of your best. The row turns yellow. Click them again, or click yourself, to go back to your own best. You can pick one player for each scenario, with and without recoil; where you have not picked anybody, it stays your own best. The pick is kept when you close the game, and you can switch between YOUR BEST and PICKED PLAYER under SCENARIOS too. When they get a better score, the bar follows once you see the list again.

**REMOVE MY SCORES** on the same page takes all your entries off. The random number is in `<game folder>\Discovery\Saved\ModData\Server\TFPractice\board-key.txt`. If you delete it or move to another PC, you count as a new player.

The leaderboard refuses scores that do not add up, but the points are counted on your own PC, so it cannot catch every cheater.

## Hits

A shot counts if you saw it hit on your screen. If hits still seem to go missing, look in `rd-server.log` (in `<game folder>\Discovery\Binaries\Win64`) for lines starting with `[TFPractice] Bullet hits` and send that file along. It starts over with every new server, so copy it before you start the next one.

## Source

`Source/TFPractice` and `Source/TFDuelsSights` are what the mods are built from. You do not need them to play. The scripts are
AngelScript (`.as`). To build, close the game and the server and run this in the game folder, which has the mod kit in `Authoring`:

    .\Authoring\Tools\Build-Mod.ps1 <path>\Source\TFPractice\mod.json -Install

After building TFDuelsSights, copy its `capabilities.json` into the built mod folder; the build does not do that.

The `make_` scripts and `ui` generate files in `Assets` and some of the scripts. Run them from the `Source` folder. `make_practice.py` also reads `TFDuels/Assets/TFDuels.json`, which is in the TFDuels repository.
