#!/bin/sh
# system-resources.sh DEST [IMAGE]
# Brings, from your own Mac, the resources of /System/Library that the Mac's frameworks read outside their own bundles, for the cache disk:
#   System/Library/Keyboard Layouts/AppleKeyboardLayouts.bundle   the layout database (HIToolbox / TSM: without it a key event has no characters,
#                                                                 "Apple Keyboard Layout (CFBundleCopyResourceURLInDirectory) failed", TSMProcessRawKeyCode -192)
#   System/Library/CoreServices/SystemAppearance.bundle            Aqua / DarkAqua asset catalogs: NSCoreUIImageRep's system appearance renderer (AppKit throws
#                                                                 when an NSImage named "NSActionTemplate"-like system image is looked up: the Apple menu of a key equivalent)
#   System/Library/CoreServices/CoreTypes.bundle                   the type icons (TrashIcon.icns, DownloadsFolder.icns, UnknownFSObjectIcon.icns ...) and the
#                                                                 type declarations: IconServices' fallback resources (AppKit asserts in NSISIconImageRepGetCGImage without them)
# The image has only empty skeletons of these bundles.  iso's rc script wsbsd_macdeps links the files from the cache disk into the tmpfs copy of /System/Library.
# IMAGE (optional): the FAT32 image of the cache disk (cache.img), copied into with mtools (not while a VM uses it).  The files are Apple's: they stay on your machine and on the cache disk, never in a repository.
set -e
DEST="${1:?destination directory}"; IMAGE="$2"
MAC="ssh -i $HOME/fbsd-vm/id_ed25519 -p 2229 -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -q alex@localhost"
mkdir -p "$DEST/System/Library"
$MAC 'cd /System/Library && tar cf - --exclude _CodeSignature "Keyboard Layouts" CoreServices/SystemAppearance.bundle CoreServices/CoreTypes.bundle' | tar xf - -C "$DEST/System/Library"
echo "$(find "$DEST/System/Library" -type f | wc -l | tr -d ' ') files, $(du -sh "$DEST/System/Library" | cut -f1)"
if [ -n "$IMAGE" ]; then mcopy -s -o -i "$IMAGE" "$DEST/System" ::/ && echo "copied into $IMAGE"; fi
