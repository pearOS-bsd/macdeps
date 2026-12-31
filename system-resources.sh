#!/bin/sh
# system-resources.sh DEST [IMAGE]
# Brings, from your own Mac, the resources of /System/Library that the Mac's frameworks read outside their own bundles, for the cache disk:
#   System/Library/Keyboard Layouts/AppleKeyboardLayouts.bundle   the layout database (HIToolbox / TSM: without it a key event has no characters,
#                                                                 "Apple Keyboard Layout (CFBundleCopyResourceURLInDirectory) failed", TSMProcessRawKeyCode -192)
#   System/Library/CoreServices/SystemAppearance.bundle            Aqua / DarkAqua asset catalogs: NSCoreUIImageRep's system appearance renderer (AppKit throws
#                                                                 when an NSImage named "NSActionTemplate"-like system image is looked up: the Apple menu of a key equivalent)
#   usr/share/langid                                               ONLY with LANGID_FROM_MAC=1 (to compare with ours): CoreNLP's language identifier (langid.inv).  The image has its
#                                                                 own since 2026-12-23 (iso build.sh LANGID=own, trained by thirdparty/langid); iso LANGID=mac links to this copy
#   usr/share/icu                                                  ONLY with ICU_FROM_MAC=1 (to compare with ours): ICU's data (icudt*.dat, icutzformat.txt).  The image has its own since
#                                                                 2026-12-23 (iso build.sh ICU_DATA=own, built by thirdparty/icu), so nothing is copied from the Mac by default
#   System/Library/CoreServices/CoreTypes.bundle                   the type icons (TrashIcon.icns, DownloadsFolder.icns, UnknownFSObjectIcon.icns ...) and the
#                                                                 type declarations: IconServices' fallback resources (AppKit asserts in NSISIconImageRepGetCGImage without them)
#   System/Library/Spotlight                                       the Spotlight importers (18 .mdimporter plug-ins, 5 MB): our mds runs them in mdworker for the text and the other
#                                                                  attributes inside files (d/darwin/mds)
#   System/Library/CoreServices/coreservicesd                      the Mac's daemon that gives programs the identifiers of the volumes (CarbonCore's FileIDTree): without it Launch Services
#                                                                  cannot register or open an application that is not on the system volume (-43)
#   System/Library/CoreServices/com.apple.NSServicesRestrictions.plist   the list of the services that stay unrestricted (3 KB): pbs (d/darwin/pbs) marks the com.apple.* services that
#                                                                 it does not list NSRestricted, and AppKit's Services menu leaves those out
#   System/Library/Services/*/Contents/Info.plist, ServicesMenu.strings   the NSServices of the system's service bundles and workflows (Set Desktop Picture, Spotlight, Summary ...): the image has
#                                                                 empty folders for them and pbs (d/darwin/pbs) reads the bundles
#   pboard                                                         the Mac's pasteboard server (/usr/libexec/pboard, the x86_64 slice, 29 KB; it runs CoreFoundation's pasteboard store from the shared cache):
#                                                                  without it NSPasteboard has no server (lsd-stub answers one message) and NSDraggingSession, copy and paste do not work
#   System/Library/Components/*/Contents/Info.plist, version.plist  the audio components (codecs, units): AudioToolbox and the Mac's AudioComponentRegistrar list them from these
#   System/Library/Components/*/Contents/Resources/*.rsrc          the component resources ('thng'): our coreservicesd's ComponentMgr reads them (CarbonCore's Component Manager
#                                                                 has no system component without them), with their *.loctable
#   System/Library/Components/AppleScript.component, JavaScript.component   whole (240 KB): the Open Scripting components' programs are on disk
#   System/Library/Components/CoreAudio.component, AudioCodecs.component   whole (about 56 MB): their programs are on disk, not in the dyld cache.  The mixers and converters are in the first
#                                                                  (without it afplay waits for ever in silence), AAC, MP3 and the other codecs in the second ('fmt?' without it)
#   System/Library/Frameworks/AudioToolbox.framework/AudioComponentRegistrar   the Mac's registrar (launchd job of d/darwin/coreaudiod): without it AudioQueue and AVAudioPlayer do not start
#   System/Library/LinguisticData/Latn, Cyrl                      the dictionaries AppKit's spell checker identifies languages with (0.3 MB)
#   System/Library/Sounds                                          the alert sounds (NSSound by name, NSBeep)
#   System/Library/LoginPlugins/BezelServices.loginPlugin/Contents/Resources/volume.aiff   the sound of the volume keys (d/darwin/bezelservices)
#   usr/bin/mdfind, mdls, mdutil, mdimport                          Spotlight's command line tools (x86_64 slices); the server is ours (github.com/pearOS-bsd/d darwin/mds)
#   usr/sbin/systemsoundserverd                                    the Mac's system sound daemon (AudioServicesPlaySystemSound), job of d/darwin/coreaudiod
#   System/Library/Security/Certificates.bundle/Contents/Resources   the system trust store (22 MB): Anchors/ (the 290 anchors, 132 more than the open security_certificates), Anchors.plist (their
#                                                                 types and policy limits), EVRoots, CertificatePinning, TrustedCTLogs, ValidUpdate.plist + valid.sqlite3 (the Valid snapshot, revocation data).
#                                                                 trustd (github.com/pearOS-bsd/Security) reads them as Apple's does; without them it has the open 158 roots (docs TRUSTD-SECD.md section 12)
# The image has only empty skeletons of these bundles.  iso's rc script wsbsd_macdeps links the files from the cache disk into the tmpfs copy of /System/Library.
# IMAGE (optional): the FAT32 image of the cache disk (cache.img), copied into with mtools (not while a VM uses it).  The files are Apple's: they stay on your machine and on the cache disk, never in a repository.
set -e
DEST="${1:?destination directory}"; IMAGE="$2"
MAC="ssh -i $HOME/fbsd-vm/id_ed25519 -p 2229 -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -q alex@localhost"
mkdir -p "$DEST/System/Library"
# Sandbox/Profiles: a program that names its profile (sandbox_init: pboard) exits when the file is not there
$MAC 'cd /System/Library && tar cf - --exclude _CodeSignature "Keyboard Layouts" CoreServices/SystemAppearance.bundle CoreServices/CoreTypes.bundle CoreServices/com.apple.NSServicesRestrictions.plist Spotlight Sandbox/Profiles' | tar xf - -C "$DEST/System/Library"
$MAC 'cd /System/Library && find Services \( -name Info.plist -o -name ServicesMenu.strings \) -type f -print0 | xargs -0 tar cf -' | tar xf - -C "$DEST/System/Library" 2>/dev/null
# the source plug-ins of the Address Book (Contacts, contactsd and AddressBookManager load them; 1.2 MB, executables)
$MAC 'cd /System/Library && tar cf - --exclude _CodeSignature "Address Book Plug-Ins"' | tar xf - -C "$DEST/System/Library"
# the account plug-ins (accountsd, Mail and Contacts load them: authentication, access and settings bundles of the account types; 5 MB)
$MAC 'cd /System/Library && tar cf - --exclude _CodeSignature Accounts' | tar xf - -C "$DEST/System/Library"
# the system trust store of the Mac (trustd's anchors and Valid snapshot; the image has the open 158 roots)
mkdir -p "$DEST/System/Library/Security"
$MAC 'cd /System/Library/Security && tar cf - Certificates.bundle/Contents/Resources' 2>/dev/null | tar xf - -C "$DEST/System/Library/Security" 2>/dev/null
# coreservicesd is a link on the Mac: tar -h takes the file (the pipe to tar x was inside a comment until now, so the file never reached the disk)
$MAC 'cd /System/Library && tar chf - CoreServices/coreservicesd' | tar xf - -C "$DEST/System/Library"
# Finder's own libraries (the four *.cannedSearch bundles: FinderKit's sidebar and the open and save panel service read them)
$MAC 'cd /System/Library && tar cf - --exclude _CodeSignature CoreServices/Finder.app/Contents/Resources/MyLibraries' | tar xf - -C "$DEST/System/Library"
# input methods (Edit > Emoji & Symbols = TISLaunchCharacterPalette -> imklaunchagent -> Launch Services -> CharacterPalette; docs/development/INPUT-METHODS.md): the text input source cache that TIS lists
# the input methods from (made on a Mac by the installer; without it TIS lists only the keyboard layouts and no palette is found), the plist of the launch agent (HIToolbox checks that the FILE exists), and the
# programs the jobs of d/darwin/inputmethodkit run (x86_64 slices): imklaunchagent, TextInputSwitcher, HIServices' XPC service, TextInputUI's CursorUIViewService, SafariPlatformSupport's helper
$MAC 'cd /System/Library && tar cf - Caches/com.apple.IntlDataCache.le Caches/com.apple.IntlDataCache.le.kbdx LaunchAgents/com.apple.imklaunchagent.plist' | tar xf - -C "$DEST/System/Library"
for P in Frameworks/InputMethodKit.framework/Versions/A/Resources/imklaunchagent CoreServices/TextInputSwitcher.app/Contents/MacOS/TextInputSwitcher \
	Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/XPCServices/com.apple.hiservices-xpcservice.xpc/Contents/MacOS/com.apple.hiservices-xpcservice \
	PrivateFrameworks/TextInputUIMacHelper.framework/Versions/A/XPCServices/CursorUIViewService.xpc/Contents/MacOS/CursorUIViewService \
	PrivateFrameworks/SafariPlatformSupport.framework/Versions/A/XPCServices/com.apple.SafariPlatformSupport.Helper.xpc/Contents/MacOS/com.apple.SafariPlatformSupport.Helper; do
	mkdir -p "$DEST/System/Library/$(dirname "$P")"; $MAC "lipo -thin x86_64 /System/Library/$P -output /tmp/imf.x86_64 && cat /tmp/imf.x86_64 && rm -f /tmp/imf.x86_64" > "$DEST/System/Library/$P" && chmod 755 "$DEST/System/Library/$P"
done
$MAC 'cd /System/Library && tar cf - --exclude MacOS --exclude _CodeSignature CoreServices/TextInputSwitcher.app Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/XPCServices PrivateFrameworks/TextInputUIMacHelper.framework/Versions/A/XPCServices PrivateFrameworks/SafariPlatformSupport.framework/Versions/A/XPCServices' | tar xf - -C "$DEST/System/Library"
$MAC 'lipo -thin x86_64 /usr/libexec/pboard -output /tmp/pboard.x86_64 && cat /tmp/pboard.x86_64 && rm -f /tmp/pboard.x86_64' > "$DEST/pboard" && chmod 755 "$DEST/pboard"
# audio: the components' property lists, the registrar, the alert sounds and the system sound daemon
$MAC 'cd /System/Library && { find Components \( -name Info.plist -o -name version.plist -o -name "*.rsrc" -o -name "*.loctable" \) -type f; find Components/CoreAudio.component Components/AudioCodecs.component Components/AppleScript.component Components/JavaScript.component -type f ! -path "*/_CodeSignature/*" ! -name Info.plist ! -name version.plist ! -name "*.rsrc" ! -name "*.loctable"; echo Frameworks/AudioToolbox.framework/AudioComponentRegistrar; find Sounds -type f; echo LoginPlugins/BezelServices.loginPlugin/Contents/Resources/volume.aiff; } | tar cf - -T -' | tar xf - -C "$DEST/System/Library"
# the spell checker's script dictionaries: AppKit reads them as soon as the word tokenizer gives words, and throws (the program dies) when they are missing
$MAC 'cd /System/Library && tar cf - LinguisticData/Latn LinguisticData/Cyrl' | tar xf - -C "$DEST/System/Library"
# Spotlight's command line tools (the image has /usr/bin/mdfind ... as links to these; our mds answers them)
mkdir -p "$DEST/usr/bin"; for t in mdfind mdls mdutil mdimport; do $MAC "lipo -thin x86_64 /usr/bin/$t -output /tmp/$t.x86_64 && cat /tmp/$t.x86_64 && rm -f /tmp/$t.x86_64" > "$DEST/usr/bin/$t" && chmod 755 "$DEST/usr/bin/$t"; done
mkdir -p "$DEST/usr/sbin"; $MAC 'cat /usr/sbin/systemsoundserverd' > "$DEST/usr/sbin/systemsoundserverd" && chmod 755 "$DEST/usr/sbin/systemsoundserverd"
mkdir -p "$DEST/usr/share"
if [ -n "${LANGID_FROM_MAC:-}" ]; then $MAC 'cd /usr/share && tar cf - langid' | tar xf - -C "$DEST/usr/share"; fi
if [ -n "${ICU_FROM_MAC:-}" ]; then $MAC 'cd /usr/share && tar cf - icu' | tar xf - -C "$DEST/usr/share"; fi
echo "$(find "$DEST/System/Library" -type f | wc -l | tr -d ' ') files, $(du -sh "$DEST/System/Library" | cut -f1)"
if [ -n "$IMAGE" ]; then mmd -i "$IMAGE" ::Data 2>/dev/null; mcopy -s -o -i "$IMAGE" "$DEST/System" ::/ && mmd -i "$IMAGE" ::/usr ::/usr/share 2>/dev/null; mcopy -o -i "$IMAGE" "$DEST/pboard" ::/pboard; mcopy -s -o -i "$IMAGE" "$DEST/usr/sbin" ::/usr/ && mcopy -s -o -i "$IMAGE" "$DEST/usr/bin" ::/usr/ && { [ -d "$DEST/usr/share/langid" ] && mcopy -s -o -i "$IMAGE" "$DEST/usr/share/langid" ::/usr/share/; :; } && { [ -d "$DEST/usr/share/icu" ] && mcopy -s -o -i "$IMAGE" "$DEST/usr/share/icu" ::/usr/share/; :; } && echo "copied into $IMAGE"; fi
