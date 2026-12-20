#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float aspect;
    vec4 accent;
    vec2 texel;
};
layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float lum(vec3 c) {
    return dot(c, vec3(0.299, 0.587, 0.114));
}

float edgeAt(vec2 uv, float r) {
    vec2 t = texel * r;
    float tl = lum(texture(newTex, uv + vec2(-t.x, -t.y)).rgb);
    float tc = lum(texture(newTex, uv + vec2(0.0, -t.y)).rgb);
    float tr = lum(texture(newTex, uv + vec2(t.x, -t.y)).rgb);
    float ml = lum(texture(newTex, uv + vec2(-t.x, 0.0)).rgb);
    float mr = lum(texture(newTex, uv + vec2(t.x, 0.0)).rgb);
    float bl = lum(texture(newTex, uv + vec2(-t.x, t.y)).rgb);
    float bc = lum(texture(newTex, uv + vec2(0.0, t.y)).rgb);
    float br = lum(texture(newTex, uv + vec2(t.x, t.y)).rgb);
    float gx = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl);
    float gy = (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr);
    return length(vec2(gx, gy));
}

float coarse(vec2 uv,  float r) {
    vec2 t = texel * r;
    float gx = lum(texture(newTex, uv + vec2(t.x, 0.0)).rgb) - lum(texture(newTex, uv - vec2(t.x, 0.0)).rgb);
    float gy = lum(texture(newTex, uv + vec2(0.0, t.y)).rgb) - lum(texture(newTex, uv - vec2(0.0, t.y)).rgb);
    return length(vec2(gx, gy));
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 ap = uv * vec2(aspect, 1.0);
    vec3 a = texture(oldTex, uv).rgb;
    vec3 b = texture(newTex, uv).rgb;
    float p = progress;

    //blueprint: the old wallpaper dims, a faint grid appears
    float dimAmt = smoothstep(0.0, 0.10, p);
    vec2 g = ap * 24.0;
    float gridLine = max(smoothstep(0.485, 0.5, abs(fract(g.x) - 0.5)), smoothstep(0.485, 0.5, abs(fract(g.y) - 0.5)));
    vec3 col = mix(a, a * 0.16 + accent.rgb * gridLine * 0.07, dimAmt);

    //drawing: strongest contours first, every region starts at its own time
    float delay = noise(ap * 7.0);
    float local = clamp(p * 1.7 - delay * 0.55, 0.0, 1.0);
    float thr = mix(2.0, 0.40, smoothstep(0.0, 0.85, local));
    float e = edgeAt(uv, 1.5);
    vec2 dx = vec2(texel.x * 2.0, 0.0);
    vec2 dy = vec2(0.0, texel.y * 2.0);
    float maxN = max(max(edgeAt(uv + dx, 1.5), edgeAt(uv - dx, 1.5)), max(edgeAt(uv + dy, 1.5), edgeAt(uv - dy, 1.5)));
    float ridge = smoothstep(-0.05, 0.0, e - maxN);
    float line = smoothstep(thr, thr + 0.10, e) * ridge * step(0.001, local);
    float hot = (1.0 - smoothstep(thr, thr + 0.45, e)) * line;
    float lineFade = 1.0 - smoothstep(0.70, 1.0, p);
    vec3 ink = accent.rgb * (0.85 + 0.9 * hot) + vec3(hot * 0.25);

    //ink: color creeps out from the lines, spread over a wide range so it never fills in one go
    float k = clamp((p - 0.35) / 0.60, 0.0, 1.0);
    float dens = coarse(uv, 6.0) + 0.8 * coarse(uv, 14.0) + 0.6 * coarse(uv, 30.0) + 0.5 * coarse(uv, 60.0) + 0.4 * coarse(uv, 110.0);
    dens = clamp(dens * 1.1, 0.0, 1.0);
    float need = (1.0 - dens) * 0.65 + noise(ap * 4.0) * 0.35;
    float m = smoothstep(need - 0.15, need + 0.15, k * 1.45 - 0.05) * smoothstep(0.30, 0.42, p);
    m = max(m, step(0.999, p));
    col = mix(col, b, m);
    col = mix(col, ink, line * lineFade * (1.0 - m * 0.85));

    fragColor = vec4(col, 1.0) * qt_Opacity;
}