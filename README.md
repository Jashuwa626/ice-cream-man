# Ice Cream Man

A Roblox party game, inspired by the Halo 3 Forge custom game of the same name. One player drives
an ice cream truck down a hill. Everybody else runs up it, hiding in safe havens along the way.

![Driving the fire truck on the volcano map](screenshots/volcano-fire-truck.jpg)

| How the runners win | How the driver wins |
|---|---|
| One reaches the top, which unlocks the rocket launcher. Then blow up the truck | Launch every runner, or last until time runs out |

## Found a problem or have an idea?

[Open an issue](../../issues/new/choose). You need a free GitHub account, and no coding.

## Want to fix something yourself?

Anybody can suggest a change. Nothing changes in the game until the owner accepts it.

**Small fixes, in the browser:** open the file here, press the pencil, make the change, and press
**Propose changes**. GitHub makes your own copy and walks you through the rest.

**Bigger changes:**

1. Press **Fork** at the top of this page, then clone your fork.
2. Install [Rokit](https://github.com/rojo-rbx/rokit) and [pesde](https://docs.pesde.dev/installation/),
   then run these in the project folder:

   ```
   rokit install
   pesde install
   rojo build places/main/default.project.json -o game.rbxl
   ```

3. Open `game.rbxl` in Roblox Studio and press Play. Coins and items don't save in a local file.
4. Make the change in the files under `places/main/src`, on a new branch. Changes made only inside
   Studio don't reach Git. `rojo serve places/main/default.project.json` sends your edits to an
   open Studio window through the Rojo plugin.
5. Push the branch and open a pull request. GitHub runs the checks for you. `CLAUDE.md` lists the
   commands to run them yourself.

## Where things are

| Folder | Holds |
|---|---|
| `places/main/src/ServerScriptService/Modules/Systems` | The game's code, one folder per feature |
| `places/main/src/ServerScriptService/Tests/Specs` | Tests |
| `docs` | Research behind the design |
| `art` | Source for the roll animation |
| `screenshots` | Pictures of the game while it was being made |
| `tools/ci` | Scripts GitHub uses to check and publish the game |
