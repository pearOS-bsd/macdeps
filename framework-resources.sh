#!/bin/sh
# framework-resources.sh DEST [IMAGE]
# Brings, from your own Mac, the resources that the Mac's frameworks (the code in the dyld cache) read from their bundles at run time:
#   AppKit      Resources/Services.loctable    the Services menu's titles (Text, Pictures, Files and Folders, No Services Apply, Services Settings...: without it the menu reads "Services Settings\U2026" literally)
#   AppKit      Resources/*.nib, Resources/Base.lproj/*.nib (NSAlertPanel.nib: -[NSAlert init] returns nil without it; the ruler's nibs; panels), en.lproj/UserInterfaceSizing.plist and the ruler loctables; without the ruler nibs
#                                              the first responder change raises "Could not load nib for text ruler accessory view" (NSBundle looks at AppKit.framework/Resources, which iso's wsbsd_macdeps fills from here) and the program dies in class_createInstance
#   AppKit      Resources/*.car + Info.plist   NSImage imageNamed: of AppKit's own images (NSScrollPocketAdditionalDimming: every titled window
#                                              of macOS 26 builds its scroll pocket from it and Swift traps on nil: SIGILL in -[NSWindow init...])
#   AppKit      Resources/*.data               the spell checker's language scoring tables (Latn1.data ...)
#   AppKit      Resources/StandardKeyBinding.dict  the key bindings (without it Escape types a character instead of cancelling a window)
#   SecurityInterface  the nibs, loctables and images of the password strength meter and the Password Assistant (SecurityAgent's new-password windows)
#   SwiftUI     Assets.car, mac-materials.json, *.loctable, *.materialrecipe, Info.plist
#   DesignLibrary  Assets.car (the images of AppKit's Aquaduck controls, which are SwiftUI views of DesignLibrary: chevron.pulldown and chevron.popup of every pop-up button (without
#               them the pop-up has no chevron and is 14 pt too narrow: the toolbar's view switcher and Group By), WindowControls/* (the glyphs of the traffic lights)); Info.plist
#   CoreUI      DesignLibrary-macOS.bundle (SwiftUI's system colours), default.metallib, DuplicateImageNames.plist, Info.plist
#   QuartzCore  default.metallib (its filters' and the glass's Metal shaders; WindowServer's glass_gpu.c loads them), Info.plist
#   RenderBox, IconRendering, CoreImage   their default.metallib (and CoreImage's ci_stdlib / ci_filters): the Metal code they run through PearMetalDriver
#   HIToolbox   Resources/Extras2.rsrc (the theme resource file, a resource fork format: HIToolbox's TTheme::Open aborts without it, and the drag image of CoreDrag, every
#               NSDraggingSession, opens it: -[NSView beginDraggingSessionWithItems:...] killed the Finder with SIGILL in abort()), HIToolbox.rsrc, the loctables, English.lproj, the TIS plists
#   QuickLookUI XPCServices/QuickLookUIService.xpc and PlugIns/*.qldisplay: the panel's remote UI (executables that are not in the dyld cache; 1.8 MB)
#   ViewBridge  XPCServices/ViewBridgeAuxiliary.xpc (the broker through which a view service and its host find each other: QuickLookUIService, the open and save panel service, text-input services)
#   Hydra       the framework binary (not in the dyld cache: Preview needs it), XPCServices/HydraRenderingService.xpc, Resources
#   AnnotationKit  Resources (the nibs, loctables and Assets.car of the markup tools: Preview dies without them)
#   QuickLook   quicklookd.app (the daemon behind QuickLook.framework; also copied to QuickLook.framework/Resources), QuickLookThumbnailing's Support/com.apple.quicklook.ThumbnailsAgent, QuickLookUI's Resources/QuickLookUIHelper.app: the programs of
#               the launchd jobs of d/darwin/quicklook (executables that are not in the dyld cache; 1 MB)
#   Security    Resources/{mdsDirectory.db,mdsObject.db,*.mds,*.mdsinfo,*.plist}  the MDS data that securityd (the file keychain daemon of github.com/pearOS-bsd/Security) installs into /private/var/db/mds
#   libobjc     /usr/lib/libobjc-trampolines.dylib (dlopened by libobjc, not in the cache; iso's wsbsd_macdeps puts it in /usr/lib)
#   SFSymbols   CoreGlyphs.bundle and CoreGlyphsPrivate.bundle (the SF Symbols: NSImage imageWithSystemSymbolName:, CoreUI's vector glyphs; the menu-bar items of ControlCenter are symbols;
#               the Mac has /System/Library/CoreServices/CoreGlyphs*.bundle as links to them, iso's wsbsd_macdeps makes the same links)
#   WebKit      XPCServices/com.apple.WebKit.{WebContent,Networking,GPU}.xpc, Resources of WebKit and WebCore (sandbox profiles), JavaScriptCore's Helpers/jsc: what a WKWebView needs on disk
# (macdeps/loaded-libraries.txt lists them.)  The image of pearOS has only skeletons of these frameworks (iso/tools/macfs.py), never Apple's files.
# DEST gets the layout of the cache disk (the disk labelled MACCACHE, mounted on /System/Volumes by iso's rc script wsbsd_macdeps, which copies
#   DEST/System/Library/Frameworks and PrivateFrameworks over the tmpfs copy of /System/Library at boot).
# IMAGE (optional): a FAT32 image of the cache disk (cache.img); the tree is copied into it with mtools (the image must not be in use by a VM).
# Needs ssh to the Mac (port 2229, key ~/fbsd-vm/id_ed25519, user alex).  The files stay on your machine and on the cache disk: they are never committed.
set -e
DEST="${1:?destination directory}"; IMAGE="$2"
MAC="ssh -i $HOME/fbsd-vm/id_ed25519 -p 2229 -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -q alex@localhost"
mkdir -p "$DEST"
# on the Mac (in sh: its login shell is zsh, whose unmatched globs are errors): the list of files (relative to /), then one tar stream of them; Versions/<letter> is the real directory
$MAC /bin/sh -s <<'MACSIDE' | tar xf - -C "$DEST"
cd / && {
	F=System/Library/Frameworks; P=System/Library/PrivateFrameworks
	for f in $F/AppKit.framework/Versions/C/Resources/*.car $F/AppKit.framework/Versions/C/Resources/Info.plist $F/AppKit.framework/Versions/C/Resources/Services.loctable; do [ -f "$f" ] && echo "$f"; done
	# AppKit's own nibs (NSAlertPanel.nib: without it -[NSAlert init] returns nil and every alert is a message to nil, runModal answers 0 at once; the ruler's, the font, colour, find, save panels' ...: 41 files, 1 MB) and the loctables of the ruler
	for f in $F/AppKit.framework/Versions/C/Resources/*.nib $F/AppKit.framework/Versions/C/Resources/Base.lproj/*.nib $F/AppKit.framework/Versions/C/Resources/en.lproj/UserInterfaceSizing.plist; do [ -f "$f" ] && echo "$f"; done
	for n in NSTextRulerAccessory NSTextRulerOptions NSRulerViewAccessibilityPanel Ruler; do f=$F/AppKit.framework/Versions/C/Resources/$n.loctable; [ -f "$f" ] && echo "$f"; done
	# the loctable of every nib we bring (the texts of the panels' labels: without NSAlertPanel.loctable the alert's buttons and the Quit label read as the keys)
	for nb in $F/AppKit.framework/Versions/C/Resources/Base.lproj/*.nib $F/AppKit.framework/Versions/C/Resources/*.nib; do [ -f "$nb" ] || continue; l=$F/AppKit.framework/Versions/C/Resources/$(basename "$nb" .nib).loctable; [ -f "$l" ] && echo "$l"; done
	f=$F/AppKit.framework/Versions/C/Resources/StandardKeyBinding.dict; [ -f "$f" ] && echo "$f"
	# the spell checker's language scoring tables (Latn1.data ..., 280 KB): without them it raises "nil URL argument" as soon as the tokenizer gives words
	for f in $F/AppKit.framework/Versions/C/Resources/*.data; do [ -f "$f" ] && echo "$f"; done
	# SecurityInterface: the Resources directory without the other languages' *.lproj (1.4 MB)
	I=$F/SecurityInterface.framework/Versions/A/Resources
	[ -d $I ] && { find $I -maxdepth 1 -type f; [ -d $I/Base.lproj ] && find $I/Base.lproj -type f; }
	# Automator.framework's resources (Assets.car, the nibs of Base.lproj, tiffs, pdfs, the loctables of its views, Info.plist: 7 MB; the two AddressBook predicate loctables, 0.7 MB, and the other
	# languages are left out): AMWorkflowView's drawRect: builds an attributes dictionary from an image it loads from here and raises "attempt to insert nil object" without it; an exception in a
	# draw cycle ends the program (Automator showed its window and died 6 s later with abort() in -[NSException hashString])
	A=$F/Automator.framework/Versions/A/Resources
	[ -d $A ] && { find $A -maxdepth 1 -type f ! -name "AddressBook*PredicateEditor.loctable" ! -name "*.strings" ! -name "AutomatorService.icns"; [ -d $A/Base.lproj ] && find $A/Base.lproj -type f; [ -d $A/en.lproj ] && find $A/en.lproj -type f ! -name "*.strings"; }
	for f in $F/SwiftUI.framework/Versions/A/Resources/Assets.car $F/SwiftUI.framework/Versions/A/Resources/mac-materials.json $F/SwiftUI.framework/Versions/A/Resources/*.loctable $F/SwiftUI.framework/Versions/A/Resources/*.materialrecipe $F/SwiftUI.framework/Versions/A/Resources/Info.plist; do [ -f "$f" ] && echo "$f"; done
	for f in $P/DesignLibrary.framework/Versions/A/Resources/Assets.car $P/DesignLibrary.framework/Versions/A/Resources/Info.plist; do [ -f "$f" ] && echo "$f"; done
	for f in $P/CoreUI.framework/Versions/A/Resources/default.metallib $P/CoreUI.framework/Versions/A/Resources/DuplicateImageNames.plist $P/CoreUI.framework/Versions/A/Resources/Info.plist; do [ -f "$f" ] && echo "$f"; done
	[ -d $P/CoreUI.framework/Versions/A/Resources/DesignLibrary-macOS.bundle ] && find $P/CoreUI.framework/Versions/A/Resources/DesignLibrary-macOS.bundle -type f
	for b in CoreGlyphs CoreGlyphsPrivate; do d=$P/SFSymbols.framework/Versions/A/Resources/$b.bundle; [ -d $d ] && find $d -type f ! -path "*/_CodeSignature/*"; done
	for f in $F/QuartzCore.framework/Versions/A/Resources/default.metallib $F/QuartzCore.framework/Versions/A/Resources/Info.plist; do [ -f "$f" ] && echo "$f"; done
	# the Metal libraries of the frameworks that draw with Metal for others (RenderBox: SwiftUI's renderer and IconServices' icon compositor asserts in RB::load_library
	# without its default.metallib; IconRendering; CoreImage's filter libraries).  The big binary archives (*_bin.metallib, archive.metallib: GPU-specific precompiled code) are left out
	for f in $P/RenderBox.framework/Versions/A/Resources/default.metallib $P/IconRendering.framework/Versions/A/Resources/default.metallib $P/IconRendering.framework/Versions/A/Resources/binary.metallib \
		$F/CoreImage.framework/Versions/A/Resources/default.metallib $F/CoreImage.framework/Versions/A/Resources/ci_stdlib.metallib $F/CoreImage.framework/Versions/A/Resources/ci_stdlib_h.metallib \
		$F/CoreImage.framework/Versions/A/Resources/ci_filters.metallib; do [ -f "$f" ] && echo "$f"; done
	H=$F/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Resources
	for f in $H/Extras2.rsrc $H/HIToolbox.rsrc $H/Info.plist $H/version.plist $H/*.loctable $H/*.png $H/TIS*.plist; do [ -f "$f" ] && echo "$f"; done
	[ -d $H/English.lproj ] && find $H/English.lproj -type f
	# the open and save panel (dev only, docs/development/WEBKIT.md sections 23 to 28): Apple's view service of AppKit (the image has our old GNUstep stand-in at this path) and FinderKit's resources (the nibs of the panel's
	# views, 2.4 MB: TagEditorView ...); the Finder.app's MyLibraries are brought by system-resources.sh.  The files are linked into the tmpfs copy of /System/Library by iso's wsbsd_macdeps
	S=$F/AppKit.framework/Versions/C/XPCServices/com.apple.appkit.xpc.openAndSavePanelService.xpc; [ -d $S ] && find $S -type f ! -path "*/_CodeSignature/*"
	K=$P/FinderKit.framework/Versions/A/Resources; [ -d $K ] && find $K -type f ! -path "*/_CodeSignature/*"
	# Quick Look (docs/development/QUICKLOOK.md): QLPreviewPanel's UI is the XPC service QuickLookUIService.xpc and the preview plug-ins (*.qldisplay, the generation extension), all real executables on disk
	Q=$F/QuickLookUI.framework/Versions/A; [ -d $Q/XPCServices ] && find $Q/XPCServices $Q/PlugIns -type f ! -path "*/_CodeSignature/*" ! -name "*.strings" ! -name "*.nib"
	# the framework's own resources: Assets.car holds the images of the panel's buttons (the close and full screen buttons are drawn from it: without it the toolbar shows the words "Button Button"), the loctables the panel's texts
	for f in $Q/Resources/Assets.car $Q/Resources/*.loctable $Q/Resources/*.css $Q/Resources/QuickLookUI.plist $Q/Resources/version.plist; do [ -f "$f" ] && echo "$f"; done
	# Hydra.framework (Preview links it): unlike other frameworks its code is a file on disk, not in the dyld cache, so the app does not start without it; with it come its rendering
	# XPC service and resources (the two Quick Look extensions of Plugins/ are not needed to open Preview)
	Y=$P/Hydra.framework/Versions/C; [ -d $Y ] && { [ -f $Y/Hydra ] && echo $Y/Hydra; find $Y/XPCServices $Y/Resources -type f ! -path "*/_CodeSignature/*"; }
	# AnnotationKit (Preview's and Quick Look's markup): its view controllers load their nibs from the framework's Resources; without them -[NSViewController view] raises "could not load the
	# nib 'AKTextAttributesViewController'" while Preview opens a document, and Preview dies (2 MB)
	A=$P/AnnotationKit.framework/Versions/A/Resources; [ -d $A ] && find $A -type f ! -path "*/_CodeSignature/*"
	# Contacts' frameworks: the Core Data models (.momd) and tables in their Resources; without them Contacts.app raises "Could not locate data model" at launch (it still needs contactsd after that)
	for fw in $F/Contacts.framework $F/AddressBook.framework $F/ContactsUI.framework $P/AddressBookCore.framework $P/ContactsPersistence.framework $P/ContactsFoundation.framework $P/ContactsUICore.framework; do
		d=$fw/Versions/A/Resources; [ -d $d ] && find $d -type f ! -path "*/_CodeSignature/*"
	done
	# the view-service broker and the programs of the Quick Look jobs (their plists are in github.com/pearOS-bsd/d, darwin/viewbridge and darwin/quicklook): executables and Info.plists only
	V=$P/ViewBridge.framework/Versions/A; [ -d $V/XPCServices ] && find $V/XPCServices -type f ! -path "*/_CodeSignature/*" ! -name "*.strings" ! -name "*.loctable"
	for a in $F/QuickLook.framework/Versions/A/Resources/quicklookd.app $Q/Resources/QuickLookUIHelper.app; do
		[ -d $a ] && find $a -type f ! -path "*/_CodeSignature/*" ! -name "*.strings" ! -name "*.loctable" ! -name "*.nib" ! -name "*.icns"
	done
	# the ThumbnailsAgent: macOS 26 has it as a real directory QuickLookThumbnailing.framework/Support (older systems: a link to Versions/A/Support)
	for t in $F/QuickLookThumbnailing.framework/Support $F/QuickLookThumbnailing.framework/Versions/A/Support; do [ -f $t/com.apple.quicklook.ThumbnailsAgent ] && { echo $t/com.apple.quicklook.ThumbnailsAgent; break; }; done
	# WebKit (docs/development/WEBKIT.md): the three XPC services that a WKWebView starts (WebContent, Networking, GPU: executables and Info.plists, they are not in the dyld cache; the jobs are in
	# github.com/pearOS-bsd/d, darwin/webkit), the resources of WebKit (sandbox profiles *.sb, strings) and WebCore, and the jsc command line tool of JavaScriptCore
	W=$F/WebKit.framework/Versions/A
	[ -d $W/XPCServices ] && find $W/XPCServices -type f ! -path "*/_CodeSignature/*" ! -name "*.strings" ! -name "*.icns"
	[ -d $W/Resources ] && find $W/Resources -type f ! -path "*/_CodeSignature/*"
	WC=$W/Frameworks/WebCore.framework/Versions/A; [ -d $WC/Resources ] && find $WC/Resources -type f ! -path "*/_CodeSignature/*"
	[ -f $F/JavaScriptCore.framework/Versions/A/Helpers/jsc ] && echo $F/JavaScriptCore.framework/Versions/A/Helpers/jsc
	# ShareKit (WKWebView's init calls +[SHKSharingService sortedServicesForServices:withContext:], which reads SHKServicesOrder.plist: without it -[NSData dataWithContentsOfURL:] gets a nil URL and
	# raises an exception that kills the UI process)
	for f in $P/ShareKit.framework/Versions/A/Resources/SHKServicesOrder.plist $P/ShareKit.framework/Versions/A/Resources/Info.plist; do [ -f "$f" ] && echo "$f"; done
	# Security: the MDS data of the framework (mdsDirectory.db, mdsObject.db, csp_capabilities_common.mds and the *.mdsinfo files: securityd's MDS_Install builds /private/var/db/mds/system from them; without
	# them the file keychains have no CSP / DL module list), version.plist and Info.plist, FDEPrefs.plist, TimeStampingPrefs.plist, SFAnalytics.plist, SecDebugErrorMessages.strings (the top level of
	# Versions/A/Resources only, 0.2 MB).  The keychain daemons of pearOS (github.com/pearOS-bsd/Security: securityd, secd) run against Apple's Security.framework of the cache
	[ -d $F/Security.framework/Versions/A/Resources ] && find $F/Security.framework/Versions/A/Resources -maxdepth 1 -type f
	# Contacts' daemons, not in the dyld cache (the jobs are in github.com/pearOS-bsd/d, darwin/contacts): contactsd (without it Core Data cannot reach the store: +[ABPerson builtInLabels] is nil and
	# Contacts dies) and AddressBookManager (com.apple.AddressBook.abd); PersonaUI's Assets.car is the plate of the monogram (without it "New Contact" raises on a nil image).  PersonaUI is in the loop below
	[ -f $F/Contacts.framework/Support/contactsd ] && echo $F/Contacts.framework/Support/contactsd
	M=$F/AddressBook.framework/Versions/A/Helpers/AddressBookManager.app; [ -d $M ] && find $M -type f ! -path "*/_CodeSignature/*"
	# the Address Book family (Contacts): ContactsPersistence holds the Core Data model of the store (without it +[ABAddressBook sharedAddressBook] raises "Could not locate data model"), the
	# others hold the localized strings (without them -[NSMenuItem initWithTitle:...] gets nil in Contacts' main nib); 5 MB
	for d in $P/AddressBookCore.framework $P/ContactsFoundation.framework $P/ContactsUICore.framework $P/ContactsPersistence.framework $F/AddressBook.framework $F/ContactsUI.framework \
		$P/Mail.framework $P/MailCore.framework $P/MailUI.framework $P/MailSupport.framework $P/MailService.framework $P/Email.framework $P/EmailCore.framework $P/EmailDaemon.framework $P/PersonaUI.framework; do
		[ -d $d/Versions/A/Resources ] && find $d/Versions/A/Resources -type f ! -path "*/_CodeSignature/*"
	done
	# Mail's daemons and accounts (the jobs are in github.com/pearOS-bsd/d, darwin/mail): maild, accountsd with the Core Data model of the accounts store (AccountsDaemon's accounts.momd:
	# without it accountsd dies) and the XPC service AccountsUISupportService ("XPC service is not properly installed" in Mail); their Resources are in the loop below
	[ -f $P/EmailDaemon.framework/Versions/A/maild ] && echo $P/EmailDaemon.framework/Versions/A/maild
	[ -f $F/Accounts.framework/Versions/A/Support/accountsd ] && echo $F/Accounts.framework/Versions/A/Support/accountsd
	for d in $F/Accounts.framework/Versions/A/Resources $P/AccountsDaemon.framework/Versions/A/Resources $P/AccountsDaemon.framework/Versions/A/XPCServices \
		$P/AccountsUISupport.framework/Versions/A/Resources $P/AccountsUISupport.framework/Versions/A/XPCServices; do
		[ -d $d ] && find $d -type f ! -path "*/_CodeSignature/*"
	done
	# Games: GameStoreKit's Resources (its VFX scene ChicletVFX_*.vfx above all: VFXWorld is loaded from it with a force unwrap, Games stops with SIGILL without it); 40 MB, in the loop below
	d=$P/GameStoreKit.framework/Versions/A/Resources; [ -d $d ] && find $d -type f ! -path "*/_CodeSignature/*"
	[ -f usr/lib/libobjc-trampolines.dylib ] && echo usr/lib/libobjc-trampolines.dylib	# libobjc dlopens it (it is not in the dyld cache): without it every AppKit program aborts at its first imp_implementationWithBlock
} > /tmp/framework-resources.list
tar cf - -T /tmp/framework-resources.list
MACSIDE
# the path HIToolbox opens is HIToolbox.framework/Resources/Extras2.rsrc: the cache disk (FAT32) has no links, so Resources/ is a copy of Versions/A/Resources/
HB="$DEST/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework"
if [ -d "$HB/Versions/A/Resources" ]; then mkdir -p "$HB/Resources" && cp -R "$HB/Versions/A/Resources/." "$HB/Resources/"; fi
# DesignLibrary: the same (the framework's bundle is found at DesignLibrary.framework/Resources, the cache disk has no links)
DL="$DEST/System/Library/PrivateFrameworks/DesignLibrary.framework"
if [ -d "$DL/Versions/A/Resources" ]; then mkdir -p "$DL/Resources" && cp -R "$DL/Versions/A/Resources/." "$DL/Resources/"; fi
# QuickLookUI: the cache disk has no links, so the framework's directories are real copies at the three places the code looks: Versions/A (the Mac's own), the top level (what NSBundle finds) and
# Quartz.framework/.../QuickLookUI.framework (QuickLookUI loads its display bundles, *.qldisplay, from this hard-coded path: /System/Library/Frameworks/Quartz.framework/Frameworks/QuickLookUI.framework/PlugIns)
QL="$DEST/System/Library/Frameworks/QuickLookUI.framework"; QQ="$DEST/System/Library/Frameworks/Quartz.framework/Versions/A/Frameworks/QuickLookUI.framework"
if [ -d "$QL/Versions/A/PlugIns" ]; then
	for d in PlugIns XPCServices; do mkdir -p "$QL/$d" "$QQ/Versions/A" && cp -R "$QL/Versions/A/$d/." "$QL/$d/" && cp -R "$QL/Versions/A/$d" "$QQ/Versions/A/" && mkdir -p "$QQ/$d" && cp -R "$QL/Versions/A/$d/." "$QQ/$d/"; done
	for d in "$QL" "$QQ"; do mkdir -p "$d/Resources" && for f in "$QL"/Versions/A/Resources/*; do [ -f "$f" ] && cp "$f" "$d/Resources/"; done; done
	# the helper app of the launchd job com.apple.quicklook.ui.helper: its path has the Quartz.framework/Frameworks link in it (the image makes that link to Versions/A/Frameworks at boot)
	[ -d "$QL/Versions/A/Resources/QuickLookUIHelper.app" ] && for d in "$QL" "$QQ"; do cp -R "$QL/Versions/A/Resources/QuickLookUIHelper.app" "$d/Resources/"; done
fi
# WebKit, WebCore, ShareKit, AnnotationKit: the cache disk has no links, so Resources/ and XPCServices/ at the top of the framework are real copies (the Mac has links to Versions/Current/...).  WebKit's XPC service entry
# point does CFBundleCreate(file:///System/Library/Frameworks/WebKit.framework) and CFBundleGetFunctionPointerForName on it (without Resources/Info.plist: CFGetTypeID(NULL), SIGSEGV in every service); the
# Networking process does CFBundleCreate(file:///System/Library/Frameworks/WebKit.framework/XPCServices/com.apple.WebKit.WebContent.xpc) and CFBundleGetInfoDictionary on it; WebCore's localized strings are looked up in WebCore.framework/Resources
for fw in "$DEST/System/Library/Frameworks/WebKit.framework" "$DEST/System/Library/Frameworks/WebKit.framework/Versions/A/Frameworks/WebCore.framework" "$DEST/System/Library/PrivateFrameworks/ShareKit.framework" "$DEST/System/Library/PrivateFrameworks/AnnotationKit.framework" \
	"$DEST/System/Library/PrivateFrameworks/AddressBookCore.framework" "$DEST/System/Library/PrivateFrameworks/ContactsFoundation.framework" "$DEST/System/Library/PrivateFrameworks/ContactsUICore.framework" \
	"$DEST/System/Library/PrivateFrameworks/ContactsPersistence.framework" "$DEST/System/Library/Frameworks/AddressBook.framework" "$DEST/System/Library/Frameworks/ContactsUI.framework" \
	"$DEST/System/Library/PrivateFrameworks/Mail.framework" "$DEST/System/Library/PrivateFrameworks/MailCore.framework" "$DEST/System/Library/PrivateFrameworks/MailUI.framework" "$DEST/System/Library/PrivateFrameworks/MailSupport.framework" \
	"$DEST/System/Library/PrivateFrameworks/MailService.framework" "$DEST/System/Library/PrivateFrameworks/Email.framework" "$DEST/System/Library/PrivateFrameworks/EmailCore.framework" "$DEST/System/Library/PrivateFrameworks/EmailDaemon.framework" "$DEST/System/Library/PrivateFrameworks/PersonaUI.framework" \
	"$DEST/System/Library/Frameworks/Accounts.framework" "$DEST/System/Library/PrivateFrameworks/AccountsDaemon.framework" "$DEST/System/Library/PrivateFrameworks/AccountsUISupport.framework" \
	"$DEST/System/Library/PrivateFrameworks/GameStoreKit.framework"; do
	for d in Resources XPCServices; do
		[ -d "$fw/Versions/A/$d" ] && mkdir -p "$fw/$d" && cp -R "$fw/Versions/A/$d/." "$fw/$d/"
	done
done
# Contacts' frameworks: the cache disk has no links, so Resources/ at the top of each is a real copy
for n in Frameworks/Contacts Frameworks/AddressBook Frameworks/ContactsUI PrivateFrameworks/AddressBookCore PrivateFrameworks/ContactsPersistence PrivateFrameworks/ContactsFoundation PrivateFrameworks/ContactsUICore; do
	fw="$DEST/System/Library/$n.framework"
	if [ -d "$fw/Versions/A/Resources" ]; then mkdir -p "$fw/Resources" && cp -R "$fw/Versions/A/Resources/." "$fw/Resources/"; fi
done
# QuickLookThumbnailing: the job's program is at Support/ (the Mac has it as a link to Versions/A/Support; the cache disk has no links)
QT="$DEST/System/Library/Frameworks/QuickLookThumbnailing.framework"
if [ -d "$QT/Versions/A/Support" ]; then mkdir -p "$QT/Support" && cp -R "$QT/Versions/A/Support/." "$QT/Support/"; fi
# quicklookd.app: the job com.apple.quicklook runs it from QuickLook.framework/Resources (a link to Versions/A/Resources on the Mac), so the cache disk needs a real copy there too
QD="$DEST/System/Library/Frameworks/QuickLook.framework"
if [ -d "$QD/Versions/A/Resources/quicklookd.app" ]; then mkdir -p "$QD/Resources" && cp -R "$QD/Versions/A/Resources/quicklookd.app" "$QD/Resources/"; fi
# Hydra: the cache disk has no links, so Resources/ and XPCServices/ at the top of the framework are real copies
HY="$DEST/System/Library/PrivateFrameworks/Hydra.framework"
for d in Resources XPCServices; do [ -d "$HY/Versions/C/$d" ] && mkdir -p "$HY/$d" && cp -R "$HY/Versions/C/$d/." "$HY/$d/"; done
# every program that a Quick Look / ViewBridge job names must be on the disk: a job whose program is missing is not loaded by the launchd of d (and Space then finds no panel service)
for p in System/Library/PrivateFrameworks/ViewBridge.framework/Versions/A/XPCServices/ViewBridgeAuxiliary.xpc/Contents/MacOS/ViewBridgeAuxiliary \
	System/Library/Frameworks/QuickLookUI.framework/Versions/A/XPCServices/QuickLookUIService.xpc/Contents/MacOS/QuickLookUIService \
	System/Library/Frameworks/QuickLookThumbnailing.framework/Support/com.apple.quicklook.ThumbnailsAgent \
	System/Library/Frameworks/QuickLook.framework/Resources/quicklookd.app/Contents/MacOS/quicklookd \
	System/Library/Frameworks/Quartz.framework/Versions/A/Frameworks/QuickLookUI.framework/Resources/QuickLookUIHelper.app/Contents/MacOS/QuickLookUIHelper; do
	[ -x "$DEST/$p" ] || echo "WARNING: $p is missing (a Quick Look job of d will not load)" >&2
done
# Liquid Glass without Metal: QuartzCore's glass shader as GLSL ES for WindowServer's GL compositor, made here from the default.metallib just copied (glass-shaders.sh).  Without the file the compositor
# draws its own older material (the Dock loses its lens), so a failure is reported at the end with a non-zero exit (the disk is still written).  GLASS_SHADERS=0: leave it out on purpose.
GLASS=ok
if [ "${GLASS_SHADERS:-1}" != 0 ]; then
	H="$(cd "$(dirname "$0")" && pwd)"; M2V="${M2V:-$HOME/pearOS/metal2vulkan/target/release/metal2vulkan}"; M2VSRC="${M2V%/target/release/metal2vulkan}"
	[ -x "$M2V" ] || { [ -f "$M2VSRC/Cargo.toml" ] && command -v cargo >/dev/null && (cd "$M2VSRC" && cargo build --release -p metal2vulkan) >&2; } || true
	M2V="$M2V" METALLIB="$DEST/System/Library/Frameworks/QuartzCore.framework/Versions/A/Resources/default.metallib" sh "$H/glass-shaders.sh" "$DEST" || GLASS=failed
fi
echo "$(find "$DEST/System/Library" -type f | wc -l | tr -d ' ') files, $(du -sh "$DEST/System/Library" | cut -f1)"
if [ -n "$IMAGE" ]; then
	mcopy -s -o -i "$IMAGE" "$DEST/System" ::/
	[ -d "$DEST/usr" ] && mcopy -s -o -i "$IMAGE" "$DEST/usr" ::/
	echo "copied into $IMAGE"
fi
if [ "$GLASS" != ok ]; then echo "ERROR: no Liquid Glass shader (glass-shaders.sh failed: it needs metal2vulkan built and spirv-cross); GLASS_SHADERS=0 to accept a disk without it" >&2; exit 1; fi
