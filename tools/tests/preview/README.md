# Preview checks

Use Godot 4.5.1 Standard from the repository root. Run the host and guest lines in separate terminals.

    godot --headless --path game --import
    godot --headless --path game -- --verify-assets
    godot --headless --path game --script ../tools/tests/preview/vehicle_smoke.gd -- --qa
    godot --headless --path game --script ../tools/tests/preview/roundtrip.gd -- host --qa
    godot --headless --path game --script ../tools/tests/preview/roundtrip.gd -- guest --qa

For room.gd pass four user arguments after the separator. Use an existing screenshot directory, then host or a client number between 1 and 7, then the total player count including the host, finally --qa. Add photo for a graphical host and omit --headless to capture images. Client 0 is an optional negative test for a duplicate nickname. Run one process per player on the same machine. The script injects a temporary score, shortens the round and checks drop-out handling. These tests use loopback.

## 2.3 checks

The first command tests key dispatch, focus, name persistence and clicking from the garage. The second checks gameplay, sprite pooling, the shared ammo count and HE results. The roundtrip test above uses a different selection for each player and checks receipt at both peers.

    godot --path game --resolution 1280x720 --script ../tools/tests/preview/nickname.gd -- --qa
    godot --headless --path game --script ../tools/tests/preview/details.gd -- --qa

For the offline comparison, create empty shots/ and build/ directories in a scratch folder. From that folder run studio.gd once per project with Godot 4.5.1 at 1920x1080, substituting absolute paths and the version word before or after. Render the UI with the newer project. Copy compare.tpl.html and make_page.py next to the two folders. Run the Python script with Python 3.13. The 2.2 source package is needed only to regenerate the earlier images.

    godot --path GAME_DIR --resolution 1920x1080 --script ABSOLUTE_STUDIO_SCRIPT -- SHOTS_DIR before
    godot --path GAME_DIR --resolution 1920x1080 --script ABSOLUTE_STUDIO_SCRIPT -- SHOTS_DIR after
    godot --path GAME_DIR --resolution 1600x900 --script ABSOLUTE_DETAILS_SCRIPT -- SHOTS_DIR --qa
    py -3.13 make_page.py

## 2.4 checks

Run systems.gd with a graphical renderer and an existing scratch directory for the captures. Run details.gd with that directory for the separate interior frame. The tests stage encounters and damage. The two-machine Tailscale path still needs separate validation.

    godot --path game --resolution 1600x900 --script ABSOLUTE_SYSTEMS_SCRIPT -- SHOTS_DIR --qa
    godot --headless --path game --script ../tools/tests/preview/damage24.gd -- --qa

To regenerate the offline viewer, copy focus.py and focus.tpl.html into the directory containing white-corridor/, shots/ and build/, then run py -3.13 focus.py. The preview tests target these new mechanics. Original historical tests referring to Contact.grade or Contact.SHIELD describe the previous deterministic model.

## 2.4.1 driving, visibility and HUD

Use a fresh user data folder for the test runner. In the commands below, supply absolute paths to the scripts and to existing output directories. The driving check exports mobility.json for the viewer. The graphical systems test stages spot, hold, expiry, repair and cooldown states. Keep the interior frame from details.gd. Run focus.py only after the JSON and captures have been generated.

    godot --headless --path game --script ABSOLUTE_DRIVE241_SCRIPT -- SHOTS_DIR --qa
    godot --path game --resolution 1600x900 --script ABSOLUTE_SYSTEMS_SCRIPT -- SHOTS_DIR --qa
    godot --path game --resolution 1600x900 --script ABSOLUTE_REVERSE241_SCRIPT -- FRAMES_DIR --qa

The optional last test generates 210 frames for a 30 fps comparison of simultaneous reverse inputs. Each side uses the player driving code.

## macOS Universal 2 preview build

The 2.6.0 preview exports as White Corridor Preview.app with a dedicated ID. Use Godot 4.5.1 Standard and install its macos.zip export template. Run these commands from the source root. On a clean checkout the import creates the project cache. Ensure the build directory exists first.

    godot --headless --editor --path game --import
    godot --headless --path game --script ABSOLUTE_MAC_NETWORK_SCRIPT -- --qa
    godot --headless --path game --export-release "macOS" "../build/WhiteCorridor-macOS.zip"
    python tools/macos/package_mac.py --rcodesign PATH_TO_RCODESIGN
    python tools/macos/verify_bundle.py build/WhiteCorridor-2.6.0-macOS-Universal.zip

Use the absolute path to tools/tests/preview/mac_network.gd in the second command. These cases exercise named adapters, macOS utun addresses, network filtering and multi-adapter selection using synthetic interface lists. The packaged preview used apple-codesign 0.29.0 for an ad hoc signature. The static verifier checks ZIP permissions, Mach-O slices, Info.plist, signatures, resource seals and individual PCK entries. Apple Developer ID, notarization and a physical Mac test remain separate.


## 2.5.0 audio and mobility

Use handling250.gd for controlled driving, slew and intercom checks. Supply a scratch directory followed by --qa. drive241.gd also exports the current 35 drive configurations. voice_settings.gd takes an output directory and exercises the player settings. For a controlled Godot encounter use the following command with an absolute output path and absolute script path.

    godot --path game --resolution 1600x900 --write-movie OUTPUT.avi --fixed-fps 30 --disable-vsync --script ABSOLUTE_CREW_MOVIE_SCRIPT -- --qa

The initial crew lines are original Mandarin text. Three local Windows voices (Microsoft Kangkang, Yaoyao and Huihui) were used to synthesize the speech for four roles. The scripts operate offline. WAV files are already included. To regenerate them, supply tools/audio/crew_zh.json and an output directory as the Manifest and OutDir arguments to voice_win.ps1 on a Windows machine with the corresponding voices. Run intercom.py with that directory as its argument. machinery.py synthesizes the new effects. Both Python scripts use NumPy. Keep crew_lines.gd in sync with the text if changing the script.

## 2.6.0 impact and structural damage

Run these commands with an absolute script path. The graphical impact test also checks individual MultiMesh transforms after collapse and restart. The movie uses controlled spawn positions, inputs and cameras, and the normal shell and collision code. The scripts output their results to stdout.

    godot --path game --resolution 1600x900 --script ABSOLUTE_IMPACT260_SCRIPT -- --qa
    godot --headless --path game --script ABSOLUTE_SAVE_SCRIPT -- --qa
    godot --path game --resolution 1600x900 --write-movie OUTPUT.avi --fixed-fps 30 --disable-vsync --script ABSOLUTE_IMPACT_MOVIE_SCRIPT -- --qa

Use tools/tests/preview/impact260.gd, tools/tests/save.gd and tools/tests/preview/impact_movie.gd, in that order. The two roundtrip.gd processes also stage a partial wall hit, destruction, a traversal check, and ram feedback with vehicle HP replication. The host and client both need protocol 26000.
