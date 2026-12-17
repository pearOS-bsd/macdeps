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
# Needs ssh to the Mac (port 2229, key ~/fbsd-vm/id_ed25519, user alex), OR, when the Mac VM cannot run (RAM), FONTS_FROM=<a mounted System volume's System/Library/Fonts>: with the VM stopped,
#   sudo qemu-nbd -r -c /dev/nbd3 ~/.local/share/reims-ctl/vms/mac/disk.qcow2; sudo chmod a+r /dev/nbd3p2; apfs-fuse -v 3 /dev/nbd3p2 /mnt/mac   (volume 3 = System; the files are in /mnt/mac/root/System/Library/Fonts)
#   FONTS_FROM=/mnt/mac/root/System/Library/Fonts sh fonts.sh DEST cache.img ; then fusermount -u /mnt/mac; sudo qemu-nbd -d /dev/nbd3
set -e
DEST="${1:?destination directory}"; IMAGE="$2"
MAC="ssh -i $HOME/fbsd-vm/id_ed25519 -p 2229 -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -q alex@localhost"
mkdir -p "$DEST/Fonts"
LIST='Keyboard.ttf "Apple Symbols.ttf" SFNS.ttf SFNSItalic.ttf SFNSMono.ttf SFNSMonoItalic.ttf SFNSRounded.ttf SFCompact.ttf SFCompactItalic.ttf SFCompactRounded.ttf Symbol.ttf ZapfDingbats.ttf Menlo.ttc Monaco.ttf LucidaGrande.ttc Geneva.ttf Helvetica.ttc LastResort.otf'
# Supplemental/: CoreText's font catalog knows the Mac's 180 families by the PATH of the file (/System/Library/Fonts/Supplemental/Charter.ttc), so a font is found only there; a name whose file is missing still gives a font,
# whose glyphs are the LastResort box (Dictionary's text face is Charter).  Add more names here when a program shows boxes (Times, Georgia, Arial ... live in Supplemental/ too).
SUPP='Charter.ttc'
mkdir -p "$DEST/Fonts/Supplemental"
if [ -n "$FONTS_FROM" ]; then (cd "$FONTS_FROM/Supplemental" && eval "tar cf - $SUPP") | tar xf - -C "$DEST/Fonts/Supplemental"; (cd "$FONTS_FROM" && eval "tar cf - $LIST") | tar xf - -C "$DEST/Fonts"; else
$MAC "cd /System/Library/Fonts/Supplemental && tar cf - $SUPP" | tar xf - -C "$DEST/Fonts/Supplemental" 2>/dev/null
$MAC 'cd /System/Library/Fonts && tar cf - Keyboard.ttf "Apple Symbols.ttf" SFNS.ttf SFNSItalic.ttf SFNSMono.ttf SFNSMonoItalic.ttf SFNSRounded.ttf SFCompact.ttf SFCompactItalic.ttf SFCompactRounded.ttf Symbol.ttf ZapfDingbats.ttf Menlo.ttc Monaco.ttf LucidaGrande.ttc Geneva.ttf Helvetica.ttc LastResort.otf' | tar xf - -C "$DEST/Fonts"; fi
echo "$(ls "$DEST/Fonts" | wc -l | tr -d ' ') fonts, $(du -sh "$DEST/Fonts" | cut -f1)"
if [ -n "$IMAGE" ]; then mcopy -o -i "$IMAGE" "$DEST"/Fonts/*.t* "$DEST"/Fonts/*.otf ::/Fonts/ && { mmd -i "$IMAGE" ::/Fonts/Supplemental 2>/dev/null; mcopy -o -i "$IMAGE" "$DEST"/Fonts/Supplemental/* ::/Fonts/Supplemental/; } && echo "copied into $IMAGE"; fi
