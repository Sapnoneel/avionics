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

const float CS = 0.115;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash2(vec2 p) {
    return vec2(hash(p), hash(p + vec2(41.7, 17.3)));
}

float lum(vec3 c) {
    return dot(c, vec3(0.299, 0.587, 0.114));
}

vec2 starPos(vec2 id) {
    vec2 sc = vec2(aspect, 1.0);
    vec2 jA = (id + 0.5 + (hash2(id) - 0.5) * 0.8) * CS;
    vec2 jB = (id + 0.5 + (hash2(id + 9.1) - 0.5) * 0.8) * CS;
    float lA = lum(texture(newTex, clamp(jA / sc, 0.0, 1.0)).rgb);
    float lB = lum(texture(newTex, clamp(jB / sc, 0.0, 1.0)).rgb);
    return lB > lA ? jB : jA;
}

vec2 segInfo(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return vec2(length(pa - ba * h), h);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 sc = vec2(aspect, 1.0);
    vec2 ap = uv * sc;
    float p = progress;
    vec3 a = texture(oldTex, uv).rgb;
    vec3 b = texture(newTex, uv).rgb;

    float dimAmt = smoothstep(0.0, 0.15, p);
    vec3 col = mix(a, a * 0.14, dimAmt);
    col += vec3(step(0.9985, hash(floor(ap * 220.0))) * 0.35 * dimAmt);

    vec2 c = floor(ap / CS);
    vec2 sp[16];
    for (int j = 0; j < 4; j++) {
        for (int i = 0; i < 4; i++) {
            sp[j * 4 + i] = starPos(c + vec2(float(i) - 1.0, float(j) - 1.0));
        }
    }

    float glow = 0.0;
    float line = 0.0;
    float field = 0.0;
    float R = mix(0.012, 0.36, smoothstep(0.50, 0.98, p));

    for ( int j = 0; j < 3; j++) {
        for (int i = 0; i < 3; i++) {
            vec2 id = c + vec2(float(i) - 1.0, float(j) - 1.0);
            vec2 s0 = sp[j * 4 + i];
            float tA = hash(id) * 0.42;
            float ls = lum(texture(newTex, clamp(s0 / sc, 0.0, 1.0)).rgb);
            float size = 0.0035 + 0.010 * ls;
            float appear = smoothstep(tA, tA + 0.08, p);
            float tw = 0.75 + 0.25 * sin(p * 28.0 + hash(id + 3.0) * 6.2831853);
            float d = length(ap - s0);
            glow += appear * tw * exp(-d * d / (size * size));
            field += appear * exp(-d * d / (R * R));

            for (int k = 0; k < 3; k++) {
                int ti = i + ((k == 0 || k == 2) ? 1 : 0);
                int tj = j + ((k == 1 || k == 2) ? 1 : 0);
                vec2 s1 = sp[tj * 4 + ti];
                vec2 id1 = c + vec2(float(ti) - 1.0, float(tj) - 1.0);
                float linkProb = (k == 2) ? 0.2 : 0.5;
                if (hash(id + vec2(float(k) * 13.7, 5.0)) < linkProb) {
                    float tB = hash(id1) * 0.42;
                    float tL = max(tA, tB) + 0.06;
                    float grow = clamp((p - tL) / 0.16, 0.0, 1.0);
                    vec2 si = segInfo(ap, s0, s1);
                    float vis = step(si.y, grow) * step(0.0001, grow);
                    line += vis * (1.0 - smoothstep(0.0, 0.0022, si.x)) * 0.8;
                }
            }
        }
    }

    float fade = 1.0 - smoothstep(0.80, 1.0, p);
    float m = smoothstep(0.18, 0.60, field) * smoothstep(0.46, 0.58, p);
    m = max(m, step(0.999, p));
    col = mix(col, b, m);
    col += (accent.rgb * (line * 0.9 + glow * 0.9) + vec3(glow * 0.35)) * fade;

    fragColor = vec4(col, 1.0) * qt_Opacity;
}