#!/usr/bin/env python3
# msl2gles.py IN.msl OUT.frag
# Turns the fragment shader that SPIRV-Cross writes as MSL (from the SPIR-V that metal2vulkan makes of a function of your own Mac's
# QuartzCore default.metallib) into GLSL ES 3.00 for WindowServer's GL compositor.  The input and the output are Apple's code in
# another form: they stay on your machine and on the cache disk (macdeps/glass-shaders.sh), never in a repository.  This converter
# is ours (BSD-2-Clause): it knows only the constructs SPIRV-Cross emits for these shaders.
#
# Interface of the output (what WindowServer binds):
#   in vec2 v_sdf, v_src             the two varyings of sdf_filter_vert (points from the shape's centre; uv in the backdrop texture)
#   uniform uvec4 U[21]              the constant block of buffer 0 (SdfFragmentUniforms + GlassBackgroundUniforms, 336 bytes)
#   uniform uint EDR[8]              buffer 1 (the EDR scale as a float's bits at word 0)
#   uniform highp sampler2D u_src    the backdrop with its mipmaps
#   out vec4 fragColor               premultiplied colour (blend ONE, ONE_MINUS_SRC_ALPHA)
# Function constants keep their defaults (false / 0): the values WindowServer's Metal path runs with (glass_gpu.c).
import re, sys

src = open(sys.argv[1]).read()
body = src[src.index('{', src.index('fragment main0_out main0')) + 1: src.rindex('}')]

TYPES = [('float4x4', 'mat4'), ('float3x3', 'mat3'), ('float2x2', 'mat2'), ('float4', 'vec4'), ('float3', 'vec3'), ('float2', 'vec2'),
         ('uint4', 'uvec4'), ('uint3', 'uvec3'), ('uint2', 'uvec2'), ('int4', 'ivec4'), ('int3', 'ivec3'), ('int2', 'ivec2'),
         ('bool4', 'bvec4'), ('bool3', 'bvec3'), ('bool2', 'bvec2'), ('half4', 'vec4'), ('half3', 'vec3'), ('half2', 'vec2')]


def split_args(s):
    """the top-level comma-separated arguments of s (no outer parentheses)"""
    out, depth, cur = [], 0, ''
    for ch in s:
        if ch in '([': depth += 1
        elif ch in ')]': depth -= 1
        if ch == ',' and depth == 0:
            out.append(cur); cur = ''
        else:
            cur += ch
    out.append(cur)
    return [a.strip() for a in out]


def find_close(s, i):
    """index of the parenthesis that closes the one at s[i]"""
    depth = 0
    for j in range(i, len(s)):
        if s[j] == '(': depth += 1
        elif s[j] == ')':
            depth -= 1
            if depth == 0: return j
    raise ValueError('unbalanced at %d' % i)


def rewrite_calls(s, name, fn):
    """replace every call name(args) (innermost first is not needed: fn gets the raw argument text, already rewritten)"""
    pat = re.compile(r'(?<![A-Za-z0-9_.:])' + re.escape(name) + r'\s*\(')
    while True:
        m = pat.search(s)
        if not m: return s
        o = m.end() - 1; c = find_close(s, o)
        inner = rewrite_calls(s[o + 1:c], name, fn)
        s = s[:m.start()] + fn(inner) + s[c + 1:]


def vec_cmp(cond):
    """an MSL vector comparison a < b as GLSL lessThan(a, b) (only at the top level of cond)"""
    depth = 0
    for i, ch in enumerate(cond):
        if ch in '([': depth += 1
        elif ch in ')]': depth -= 1
        elif depth == 0 and ch in '<>':
            op = ch; j = i + 1
            if j < len(cond) and cond[j] == '=': op += '='; j += 1
            a, b = cond[:i].strip(), cond[j:].strip()
            f = {'<': 'lessThan', '>': 'greaterThan', '<=': 'lessThanEqual', '>=': 'greaterThanEqual'}[op]
            return '%s(%s, %s)' % (f, a, b)
    return cond


s = body
s = s.replace('constant auto& _7 = *(constant _5*)spvBufferAliasSet0Binding1;', '')
s = s.replace('constant auto& _15 = *(constant _13*)spvBufferAliasSet0Binding1;', '')
s = s.replace('main0_out out = {};', '')
s = s.replace('return out;', 'return;')
s = s.replace('out.m_28', 'fragColor').replace('in.m_31', 'v_sdf').replace('in.m_32', 'v_src')
s = s.replace('_24._m0', '0u').replace('_24._m1', '0u')
s = re.sub(r'_15\._m0\[', 'U[', s)
s = re.sub(r'_20\._m0\[', 'EDR[', s)
s = s.replace('precise::', '')
s = s.replace('discard_fragment()', 'discard')
# _7._m0[expr] -> W32(expr)
while '_7._m0[' in s:
    i = s.index('_7._m0['); depth = 0
    for j in range(i + 6, len(s)):
        if s[j] == '[': depth += 1
        elif s[j] == ']':
            depth -= 1
            if depth == 0: break
    s = s[:i] + 'W32(' + s[i + 7:j] + ')' + s[j + 1:]
# texture sampling: _69.sample(_69Smplr, uv, level(L))
while '_69.sample(' in s:
    i = s.index('_69.sample('); o = i + len('_69.sample'); c = find_close(s, o)
    a = split_args(s[o + 1:c]); lv = a[2]
    assert lv.startswith('level('), lv
    s = s[:i] + 'textureLod(u_src, %s, %s)' % (a[1], lv[len('level('):-1]) + s[c + 1:]
s = rewrite_calls(s, 'as_type<half4>', lambda a: ('H4(%s)' % a))
s = rewrite_calls(s, 'as_type<float4>', lambda a: 'uintBitsToFloat(%s)' % a)
s = rewrite_calls(s, 'as_type<float2>', lambda a: 'uintBitsToFloat(%s)' % a)
s = rewrite_calls(s, 'as_type<float>', lambda a: 'uintBitsToFloat(%s)' % a)
s = rewrite_calls(s, 'as_type<uint>', lambda a: 'floatBitsToUint(%s)' % a)
s = rewrite_calls(s, 'half', lambda a: 'H(%s)' % a)
s = rewrite_calls(s, 'rsqrt', lambda a: 'inversesqrt(%s)' % a)
s = rewrite_calls(s, 'fma', lambda a: 'FMA(%s)' % a)
s = rewrite_calls(s, 'isunordered', lambda a: '(%s)' % ' || '.join('isnan(%s)' % x for x in split_args(a)))
s = rewrite_calls(s, 'select', lambda a: (lambda x: 'mix(%s, %s, %s)' % (x[0], x[1], vec_cmp(x[2])))(split_args(a)))
for t, g in TYPES: s = re.sub(r'\b%s\b' % t, g, s)
# struct literals _N{ a, b } -> constructors _N(a, b)
while re.search(r'\b(_\d+)\{', s):
    m = re.search(r'\b(_\d+)\{', s); i = m.end() - 1; depth = 0
    for j in range(i, len(s)):
        if s[j] == '{': depth += 1
        elif s[j] == '}':
            depth -= 1
            if depth == 0: break
    s = s[:i] + '(' + s[i + 1:j] + ')' + s[j + 1:]

# the constants before the function (function constants with their defaults, the derived ones, the zero vectors)
head = src[:src.index('fragment main0_out main0')]
consts = ['const bool _9 = false;', 'const bool _21 = false;', 'const uint _33 = 0u;']
for m in re.finditer(r'^constant (uint|bool) (_\d+) = \((.*)\);$', head, re.M):
    consts.append('const %s %s = (%s);' % (m.group(1), m.group(2), m.group(3)))
for m in re.finditer(r'^constant (float\d?) (_\d+) = \{\};$', head, re.M):
    t = dict(TYPES).get(m.group(1), m.group(1)); consts.append('const %s %s = %s(0.0);' % (t, m.group(2), t))
structs = []
for m in re.finditer(r'^struct (_\d+)\n\{\n((?:    .*\n)*?)\};', head, re.M):
    if m.group(1) in ('_5', '_13', '_18', '_22'): continue
    fields = m.group(2)
    for t, g in TYPES: fields = re.sub(r'\b%s\b' % t, g, fields)
    structs.append('struct %s\n{\n%s};' % (m.group(1), fields))

out = """#version 300 es
// Generated on this machine by macdeps/tools/msl2gles.py from QuartzCore's glass_background_sdf_lpf (your own Mac's default.metallib). Not for a repository.
precision highp float;
precision highp int;
in vec2 v_sdf;
in vec2 v_src;
out vec4 fragColor;
uniform uvec4 U[21];
uniform uint EDR[8];
uniform highp sampler2D u_src;
uint W32(uint i) { return U[i >> 2u][i & 3u]; }	// i: a 32-bit word index
float H(float x) { return unpackHalf2x16(packHalf2x16(vec2(x, 0.0))).x; }
vec2 H(vec2 x) { return unpackHalf2x16(packHalf2x16(x)); }
vec3 H(vec3 x) { return vec3(H(x.xy), H(x.z)); }
vec4 H(vec4 x) { return vec4(H(x.xy), H(x.zw)); }
vec4 H4(uvec2 w) { return vec4(unpackHalf2x16(w.x), unpackHalf2x16(w.y)); }
float FMA(float a, float b, float c) { return a * b + c; }
vec2 FMA(vec2 a, vec2 b, vec2 c) { return a * b + c; }
vec3 FMA(vec3 a, vec3 b, vec3 c) { return a * b + c; }
vec4 FMA(vec4 a, vec4 b, vec4 c) { return a * b + c; }
""" + '\n'.join(structs) + '\n' + '\n'.join(consts) + '\nvoid main()\n{' + s + '}\n'
open(sys.argv[2], 'w').write(out)
