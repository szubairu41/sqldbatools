# Small Hours

A Roblox horror hide-and-escape game. You are two inches tall, trapped in an ordinary house at night. The Landlord is not two inches tall.

![Preview](preview.png)

*Preview drawn from the game's own layout data, not a Roblox screenshot.*

## Play it

1. Download `SmallHours.rbxlx` and open it in Roblox Studio (File > Open from File).
2. Press **Play** (F5). A round starts after 15 seconds, and one player is enough.
3. To test with friends locally: Test tab > Clients and Servers > 2 or more players.
4. To publish: File > Publish to Roblox.

## How it works

- Find glowing batteries (3 to 7, depending on player count) and carry them, one at a time, to the battery box by the kitchen cat door. When it is full, the door opens: run.
- The Landlord patrols, hears sprinting, spots flashlights from further away, and gets faster with every battery.
- Hide inside boxes, slippers and cans. If he saw you climb in, he pulls you out. Stay over 25 seconds and you rustle.
- Caught players go in the glass jar on the coffee table until a friend opens the latch, or they wriggle free. The third catch is the last.
- You have 8 minutes.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Sprint | Shift | L3 |
| Flashlight | F | Y |
| Hide / use | E | X |
| Climb out | Q | B |
| Watch others when out | V | X |

Touch buttons appear on phones.

## Change it

- `src/shared/Config.luau`: speeds, lives, round length, how sharp his senses are, sounds.
- `src/shared/Layout.luau`: rooms, furniture, hiding places, battery spots.
- `src/shared/Rig.luau`: what he looks like and how he walks.

The same scripts are inside the place file, so you can edit them in Studio (ReplicatedStorage > Shared). To work from these files instead, use [Rojo](https://rojo.space): `rojo build -o SmallHours.rbxlx`.

**Sounds are placeholders** (built-in engine sounds, pitched down). Swap in ids from the Creator Store in `Config.luau`.

## Tests

With [Lune](https://lune-org.github.io/docs) installed, from this folder: `lune run tests/house`, `lune run tests/brain`, `lune run tests/game`. They check that everything is reachable at player size, that the Landlord can navigate and behaves, and that full rounds work on a mock engine.
