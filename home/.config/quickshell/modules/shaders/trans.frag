#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float aspect;
    int mode;
    vec4 accent;
};
layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 q = (uv - 0.5) * vec2(aspect, 1.0);
    vec3 a = texture(oldTex, uv).rgb;
    vec3 b = texture(newTex, uv).rgb;
    vec3 col = a;
    float fadeOut = 1.0 - smoothstep(0.90, 1.0, progress);

    if (mode == 0) {
        col = mix(a, b, smoothstep(0.0, 1.0, progress));
    } else if (mode == 1) {
        float ang = fract(atan(q.x, -q.y) / 6.2831853);
        float rev = step(ang, progress);
        float beam = smoothstep(0.02, 0.0, abs(ang - progress));
        float trail = rev * smoothstep(0.22, 0.0, progress - ang);
        col = mix(a, b, rev);
        col += accent.rgb * (beam * 0.9 + trail * 0.18) * fadeOut;
    } else if (mode == 2) {
        float maxR = length(vec2(aspect, 1.0) * 0.5);
        float r = length(q) / maxR;
        float p = progress * 1.05;
        float rev = step(r, p);
        float ring = smoothstep(0.02, 0.0, abs(r - p));
        col = mix(a, b, rev);
        col += accent.rgb * ring * 0.9 * fadeOut;
    } else if (mode == 3) {
        float rev = step(uv.y, progress);
        float line = smoothstep(0.006, 0.0, abs(uv.y - progress));
        float glow = smoothstep(0.08, 0.0, abs(uv.y - progress)) * 0.25;
        float stripes = 0.92 + 0.08 * sin(uv.y * 1620.0);
        col = mix(a, b, rev) * mix(1.0, stripes, glow * 4.0);
        col += accent.rgb * (line * 0.9 + glow) * fadeOut;
    } else {
        vec2 cell = vec2(floor(uv.x * 22.0), floor(uv.y * 34.0));
        float on = step(hash(cell), progress * 1.1);
        float amp = sin(progress * 3.14159265);
        float jitter = (hash(vec2(cell.y, floor(progress * 18.0))) - 0.5) * 0.10 * amp;
        vec2 uvs = vec2(uv.x + jitter * step(0.5, hash(vec2(cell.y, 7.0))), uv.y);
        float split = 0.006 * amp;
        vec3 ca = vec3(texture(oldTex, uvs + vec2(split, 0.0)).r, texture(oldTex, uvs).g, texture(oldTex, uvs - vec2(split, 0.0)).b);
        vec3 cb = vec3(texture(newTex, uvs + vec2(split, 0.0)).r, texture(newTex, uvs).g, texture(newTex, uvs - vec2(split, 0.0)).b);
        col = mix(ca, cb, on);
        col += accent.rgb * step(0.97, hash(cell + floor(progress * 30.0))) * 0.5 * amp;
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}