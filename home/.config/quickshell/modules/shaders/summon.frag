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

float ringLine(float r, float radius, float w) {
    return 1.0 - smoothstep(0.0, w, abs(r - radius));
}

float triEdge(vec2 q, float R, float rot) {
    float c = cos(rot);
    float s = sin(rot);
    q = vec2(c * q.x - s * q.y, s * q.x + c * q.y);
    float seg = 2.0943951;
    float aa = mod(atan(q.y, q.x) + seg * 0.5, seg) - seg * 0.5;
    vec2 pq = length(q) * vec2(cos(aa), sin(aa));
    float apothem = R * 0.5;
    float halfSide = R * 0.8660254;
    return length(vec2(pq.x - apothem, max(abs(pq.y) - halfSide, 0.0)));
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 q = (uv - 0.5) * vec2(aspect, 1.0);
    float r = length(q);
    float ang = fract(atan(q.x, -q.y) / 6.2831853);
    float p = progress;
    vec3 a = texture(oldTex, uv).rgb;
    vec3 b = texture(newTex, uv).rgb;

    vec3 col = mix(a, a * 0.20, smoothstep(0.0, 0.18, p));

    //rune circle, drawn ring by ring
    float d1 = smoothstep(0.02, 0.40, p);
    float d2 = smoothstep(0.10, 0.50, p);
    float d3 = smoothstep(0.18, 0.58, p);
    float d4 = smoothstep(0.30, 0.60, p);

    float rune = 0.0;
    float arc1 = step(ang, d1);
    rune += ringLine(r, 0.40, 0.0035) * arc1;
    rune += ringLine(r, 0.425, 0.002) * step(0.5, fract(ang * 90.0)) * arc1 * 0.8;
    rune += ringLine(r, 0.40, 0.012) * (1.0 - smoothstep(0.0, 0.025, abs(ang - d1))) * smoothstep(0.0, 0.03, d1) * 0.9;
    float angR = fract(ang - p * 0.35);
    rune += ringLine(r, 0.325, 0.003) * step(0.5, fract(angR * 40.0)) * step(ang, d2);
    float angI = fract(ang + p * 0.5);
    rune += ringLine(r, 0.235, 0.004) * step(0.7, fract(angI * 28.0)) * step(ang, d3);
    float tri1 = 1.0 - smoothstep(0.0, 0.003, triEdge(q, 0.23, p * 1.6));
    float tri2 = 1.0 - smoothstep(0.0, 0.003, triEdge(q, 0.23, p * 1.6 + 1.0471976));
    rune += (tri1 + tri2) * d4 * 0.9;

    //burst: the new wallpaper opens from the center
    float maxR = length(vec2(aspect, 1.0) * 0.5);
    float bp = smoothstep(0.42, 0.96, p);
    float burstR = bp * maxR * 1.05;
    float rev = step(r, burstR);
    float edge = ringLine(r, burstR, 0.012) * smoothstep(0.0, 0.05, bp);
    float runeFade = 1.0 - smoothstep(0.78, 1.0, p);
    float bloomFade = 1.0 - smoothstep(0.90, 1.0, p);

    col = mix(col, b, rev);
    col += accent.rgb * (rune * runeFade * 1.1 + edge * bloomFade * 1.3);
    col += accent.rgb * 0.15 * rev * (1.0 - smoothstep(0.0, 0.12, burstR - r)) * bloomFade;

    fragColor = vec4(col, 1.0) * qt_Opacity;
}