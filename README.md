# macdeps

Brings what Apple owns from **your own Mac** to the test machine.  This repository holds **scripts and lists only — no Apple files**.

- `macdeps.sh PROGRAM [loops]` — runs a Mac program through the real dyld on the FreeBSD machine; every "Library not loaded: PATH" is fetched from the Mac (the path itself, or the same path in its cryptex) and put where dyld looks next, until the program loads.
- `app-resources.sh DEST [IMAGE]` — the `Info.plist`, icon files (`*.icns`) and asset catalog (`Assets.car`) of the Mac's system applications (/System/Applications, CoreServices, Safari's cryptex), in the layout of the cache disk (MACCACHE, mounted on /System/Volumes); with IMAGE it copies them into that FAT32 image (mtools). The image of pearOS has only skeletons of these bundles; Launch Services, IconServices and the Dock read these files.
- `framework-resources.sh DEST [IMAGE]` — the resources the Mac's frameworks read from their own bundles: AppKit's asset catalogs and `Info.plist` (without `NSScrollPocketAdditionalDimming` every titled window of macOS 26 traps: SIGILL in `-[NSWindow initWithContentRect:...]`), SwiftUI's and CoreUI's catalogs and colours, QuartzCore's `default.metallib` (WindowServer's glass shaders); in the layout of the cache disk, linked over `/System/Library` at boot by iso's `wsbsd_macdeps`.
- `system-resources.sh DEST [IMAGE]` — what the Mac's frameworks read in /System/Library outside their bundles: `Keyboard Layouts` (key events get no characters without it), `CoreServices/SystemAppearance.bundle` (AppKit's system appearance catalogs) and `CoreServices/CoreTypes.bundle` (type icons: the Trash and Downloads tiles, IconServices' fallbacks), for the cache disk.
- `fonts.sh DEST [IMAGE]` — the fonts CoreText reads from /System/Library/Fonts (there is no font daemon): `Keyboard.ttf` (the glyphs of the key equivalents in menus: without it they are the LastResort box with a "?"), `Apple Symbols.ttf`, the SF variants, Menlo, Monaco ...; for the cache disk (`Fonts/`).
- `glass-shaders.sh DEST [IMAGE]` — QuartzCore's Liquid Glass shader (`glass_background_sdf_lpf` of your Mac's `default.metallib`) as GLSL ES 3.00 for WindowServer's GL compositor on machines without Metal: metal2vulkan -> SPIR-V -> SPIRV-Cross (MSL) -> `tools/msl2gles.py` (ours), for the cache disk (Apple's code in another form: never in a repository).
- `feature-flags.sh DEST [IMAGE]` — the Mac's /System/Library/FeatureFlags (os_feature_enabled reads them; without them every flag is off and Mac programs take other paths), for the cache disk.
- `loaded-libraries.txt` — the libraries that had to be brought this way for the Dock/Finder stack (28).
- `stack-files.txt` — the files of the Mac userland the stack uses (1282 paths: shell tools, daemons, bundles).

Needs ssh to the FreeBSD machine (port 2222) and to the Mac (port 2229), same key.  What is copied stays on the machine and is never committed.

## Audio
`system-resources.sh` also brings what sound needs besides the dyld cache: the audio components' `Info.plist` files, `CoreAudio.component` and `AudioCodecs.component` whole (their programs are not in the dyld cache), `AudioComponentRegistrar`, the alert sounds, the volume keys' `volume.aiff` and `/usr/sbin/systemsoundserverd`.  They run as launchd jobs of `d/darwin/coreaudiod` next to pearOS's own `coreaudiod`.
