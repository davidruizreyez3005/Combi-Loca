# NEZA: Puro Barrio

An arcade driving game set in the real streets of Ciudad Nezahualcóyotl.
Built with Godot 4.8 for Android phones (arm64, Android 7 or newer).

**Now:** milestone 0, a small test screen that proves the build works. There is no game yet.

## Put the game on your phone

### Option A: GitHub Actions

1. Sign in to GitHub in your phone's browser and open this repository.
2. Open **Actions**, then the newest **Android** run with a green check.
3. Scroll to **Artifacts** and tap **neza-debug-apk**. You get a ZIP file.
4. Open the ZIP in your Files app and tap `neza-debug.apk`.
5. If Android asks, allow your browser or Files app to install unknown apps.
6. Tap **Install**, then **Open**.

If you cannot see the artifact, turn on "Desktop site" in the browser menu.

### Option B: Google Colab

1. Open the [build notebook](https://colab.research.google.com/github/davidruizreyez3005/Combi-Loca/blob/claude/relaxed-goodall-ymf9qk/colab/build_debug_apk.ipynb).
2. Choose **Runtime > Run all** and wait for the last cell.
3. Your browser downloads `neza-debug.apk`. Install it as in steps 5 and 6 above.

### "App not installed" or "package conflicts"

Builds from different places are signed with different test keys, and Android refuses to
mix them. Uninstall the old version and install the new one. This deletes your saved game.
To avoid it for GitHub builds, add the optional debug key in [docs/RELEASE.md](docs/RELEASE.md).

## Correct the slang

All game text is in [game/data/i18n/strings.csv](game/data/i18n/strings.csv).
Edit the `es` column. Put a sentence in "double quotes" if it has a comma,
and leave codes such as `%d` as they are.

## Build on a Linux computer

```bash
tools/build/setup_toolchain.sh all   # downloads everything into .toolchain/
tools/build/run_tests.sh
tools/build/export_android.sh debug  # writes build/neza-debug.apk
```

Tool versions are pinned in one file: [tools/build/versions.env](tools/build/versions.env).

## More

- [Design, folders and risks](docs/DESIGN.md)
- [Facts for you to verify](docs/VERIFY.md)
- [Signed releases](docs/RELEASE.md)
- [Asset sources and licenses](docs/ASSETS.md)

Map data, from milestone 2: © OpenStreetMap contributors, available under the
[Open Database License](https://www.openstreetmap.org/copyright).
