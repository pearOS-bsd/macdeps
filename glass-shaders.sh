#!/bin/sh
# glass-shaders.sh DEST [IMAGE]
# QuartzCore's Liquid Glass shader for WindowServer's GL compositor (machines without Metal: the ISO).  From YOUR Mac's
# /System/Library/Frameworks/QuartzCore.framework/Versions/A/Resources/default.metallib, on this machine:
#   metal2vulkan (github.com/pearOS-bsd/metal2vulkan, a tool here)  ->  SPIR-V of sdf_filter_vert_lpf + glass_background_sdf_lpf
#   SPIRV-Cross --msl                                                ->  MSL text
#   tools/msl2gles.py (ours)                                         ->  GLSL ES 3.00
# DEST gets System/Library/Frameworks/QuartzCore.framework/Versions/A/Resources/glass_background_sdf_lpf.gles.frag (iso's wsbsd_macdeps links the
# framework resources of the cache disk into /System/Library; WindowServer loads that path, WS_GLASS_GLSL overrides it).
# The output is Apple's shader in another form: it stays on your machine and on the cache disk, never in a repository.
# Env: METALLIB (a local default.metallib instead of fetching it), M2V (the metal2vulkan binary), M2V_PROFILE (a Khronos profile).
set -e
DEST="${1:?destination directory}"; IMAGE="$2"; H="$(cd "$(dirname "$0")" && pwd)"
M2V="${M2V:-$HOME/pearOS/metal2vulkan/target/release/metal2vulkan}"
PROF="${M2V_PROFILE:-$HOME/pearOS/metal2vulkan/crates/metal2vulkan-validation/profiles/gate-lavapipe-x86_64.json}"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
if [ -n "$METALLIB" ]; then cp "$METALLIB" "$T/qc.metallib"
else
	MAC="ssh -i $HOME/fbsd-vm/id_ed25519 -p 2229 -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -q alex@localhost"
	$MAC 'cat /System/Library/Frameworks/QuartzCore.framework/Versions/A/Resources/default.metallib' > "$T/qc.metallib"
fi
# the vertex layout WindowServer's Metal path gives sdf_filter_vert (glass_gpu.c): position float4 @0, sdf_uv float2 @16, src_uv float2 @24, stride 32
cat > "$T/vd.json" <<'J'
{"layouts":{"0":{"stride":32,"step_function":"PerVertex","step_rate":1}},"attributes":{"0":{"format":"Float4","offset":0,"buffer_index":0},"1":{"format":"Float2","offset":16,"buffer_index":0},"2":{"format":"Float2","offset":24,"buffer_index":0}}}
J
"$M2V" "$T/qc.metallib" "$T/bg.spv" --profile "$PROF" --function sdf_filter_vert_lpf --fragment glass_background_sdf_lpf --color-format 0:BGRA8Unorm --vertex-descriptor "$T/vd.json"
spirv-cross "$T/bg.frag.spv" --msl --msl-version 20300 > "$T/bg.frag.msl"
R="$DEST/System/Library/Frameworks/QuartzCore.framework/Versions/A/Resources"; mkdir -p "$R"
python3 "$H/tools/msl2gles.py" "$T/bg.frag.msl" "$R/glass_background_sdf_lpf.gles.frag"
command -v glslangValidator >/dev/null && glslangValidator -S frag "$R/glass_background_sdf_lpf.gles.frag" >/dev/null && echo "GLSL ES checked"
echo "wrote $R/glass_background_sdf_lpf.gles.frag"
if [ -n "$IMAGE" ]; then mcopy -s -o -i "$IMAGE" "$DEST/System" ::/ && echo "copied into $IMAGE"; fi
