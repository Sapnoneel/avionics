#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float lightness;
};

vec3 hsl2rgb(float h, float s, float l) {
    vec3 k = mod(vec3(0.0, 8.0, 4.0) + h * 12.0, 12.0);
    float a = s * min(l, 1.0 - l);
    vec3 f = clamp(min(k - 3.0, 9.0 - k), -1.0, 1.0);
    return l - a * f;
}

void main() {
    vec2 p = qt_TexCoord0 * 2.0 - 1.0;
    float d = length(p);
    float h = fract(atan(p.y, p.x) / 6.2831853 + 1.0);
    vec3 rgb = hsl2rgb(h, min(d, 1.0), lightness);
    float edge = 1.0 - smoothstep(0.985, 1.0, d);
    fragColor = vec4(rgb * edge, edge) * qt_Opacity;
}