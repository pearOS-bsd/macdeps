#!/bin/sh
# fonts.sh DEST [IMAGE]
# Brings, from your own Mac, the fonts that CoreText needs at run time and that the cache disk did not have (it had SFNS, SFNSItalic, SFNSMono, Helvetica and LastResort only), for the cache disk's Fonts/ directory
# (iso's rc script wsbsd_macdeps copies Fonts/* into the tmpfs copy of /System/Library/Fonts at boot; there is no font daemon: CoreText reads the directory itself):
#   Keyboard.ttf        the modifier key glyphs and the key caps of the menus' key equivalents (the Mac's menus draw "command N" with the UI font type kCTFontUIFontMenuItemCmdKey = this font; without it
#                       every glyph of a key equivalent is the LastResort box with a "?")
#   Apple Symbols.ttf   the fallback of symbols (arrows, check marks, math, technical signs) that SF does not have
#   SFNSMonoItalic, SFNSRounded, SFCompact*   the other SF variants that AppKit asks for by name
#   Symbol, ZapfDingbats, Menlo, Monaco, LucidaGrande, Geneva   old fonts that programs name explicitly
# IMAGE (optional): the FAT32 image of the cache disk (cache.img), copied into with mtools (not while a VM uses it).  The files are Apple's: they stay on your machine and on the cache disk, never in a repository.
# Needs ssh to the Mac (port 2229, key ~/fbsd-vm/id_ed25519, user alex).
set -e
DEST="${1:?destination directory}"; IMAGE="$2"
MAC="ssh -i $HOME/fbsd-vm/id_ed25519 -p 2229 -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -q alex@localhost"
mkdir -p "$DEST/Fonts"
$MAC 'cd /System/Library/Fonts && tar cf - Keyboard.ttf "Apple Symbols.ttf" SFNS.ttf SFNSItalic.ttf SFNSMono.ttf SFNSMonoItalic.ttf SFNSRounded.ttf SFCompact.ttf SFCompactItalic.ttf SFCompactRounded.ttf Symbol.ttf ZapfDingbats.ttf Menlo.ttc Monaco.ttf LucidaGrande.ttc Geneva.ttf Helvetica.ttc LastResort.otf' | tar xf - -C "$DEST/Fonts"
echo "$(ls "$DEST/Fonts" | wc -l | tr -d ' ') fonts, $(du -sh "$DEST/Fonts" | cut -f1)"
if [ -n "$IMAGE" ]; then mcopy -o -i "$IMAGE" "$DEST"/Fonts/* ::/Fonts/ && echo "copied into $IMAGE"; fi
