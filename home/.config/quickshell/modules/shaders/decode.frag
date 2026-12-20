#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float aspect;
    vec4 accent;
};
layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;
layout(binding = 3) uniform sampler2D glyphTex;

const float N = 10.0;
const float CH = 0.0222;
const float CW = 0.0111;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float lum(vec3 c) {
    return dot(c, vec3(0.299, 0.587, 0.114));
}

float cellLum(sampler2D t, vec2 cc, vec2 off) {
    float s = 0.0;
    s += lum(texture(t, clamp(cc + vec2(-off.x, -off.y), 0.0, 1.0)).rgb);
    s += lum(texture(t, clamp(cc + vec2(off.x, -off.y), 0.0, 1.0)).rgb);
    s += lum(texture(t, clamp(cc + vec2(-off.x, off.y), 0.0, 1.0)).rgb);
    s += lum(texture(t, clamp(cc + vec2(off.x, off.y), 0.0, 1.0)).rgb);
    return s * 0.25;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 sc = vec2(aspect, 1.0);
    vec2 ap = uv * sc;
    vec2 cs = vec2(CW, CH);
    vec2 cid = floor(ap / cs);
    vec2 cuv = fract(ap / cs);
    vec2 cc = clamp((cid + 0.5) * cs / sc, 0.0, 1.0);
    vec2 off = cs * 0.25 / sc;
    float cols = aspect / CW;
    float p = progress;

    vec3 oldImg = texture(oldTex, uv).rgb;
    vec3 newImg = texture(newTex, uv).rgb;
    float la = cellLum(oldTex, cc, off);
    float lb = cellLum(newTex, cc, off);

    float tc = hash(cid);
    float wave = cid.x / cols;
    float s1 = smoothstep(0.0, 0.18, p - tc * 0.12);
    float s2 = clamp((p - 0.24 - wave * 0.22) / 0.26, 0.0, 1.0);
    float s3 = smoothstep(0.0, 1.0, clamp((p - 0.60 - tc * 0.22) / 0.16, 0.0, 1.0));

    float lmid = mix(la, lb, s2);
    float scrambling = (s2 > 0.001 && s2 < 0.999) ? 1.0 : 0.0;
    float gBase = floor(clamp(lmid, 0.0, 1.0) * (N - 1.0) + 0.5);
    float gRnd = floor(hash(cid + floor(p * 30.0)) * N);
    float useRnd = scrambling * step(hash(cid * 1.7 + floor(p * 30.0)), 0.7);
    float g = mix(gBase, gRnd, useRnd);

    float cov = texture(glyphTex, vec2((g + clamp(cuv.x, 0.02, 0.98)) / N, cuv.y)).r;
    vec3 inkC = mix(accent.rgb, vec3(1.0), 0.20) * (0.55 + 0.6 * lmid);
    vec3 ascii = vec3(0.02) + cov * inkC;

    vec3 col = mix(oldImg, ascii, s1);
    col = mix(col, newImg, s3);
    col = mix(col, newImg, step(0.999, p));
    fragColor = vec4(col, 1.0) * qt_Opacity;
}