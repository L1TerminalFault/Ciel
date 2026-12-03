/* Ported to Qt from Paper Shaders (neuro-noise)
 * https://github.com/paper-design/shaders
 * Copyright Lost Coast Labs, Inc. (http://paper.design)
 * Check the package LICENSE before shipping. */
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec4 colorFront;
    vec4 colorMid;
    vec4 colorBack;
    float brightness;
    float contrast;
    float time;
    float zoom;
};

// STAND-IN for rotation2 from shader-utils.js
vec2 rotate(vec2 uv, float th) {
    return mat2(cos(th), sin(th), -sin(th), cos(th)) * uv;
}

float neuroShape(vec2 uv, float t) {
    vec2 sine_acc = vec2(0.);
    vec2 res = vec2(0.);
    float scale = 8.;

    for (int j = 0; j < 15; j++) {
        uv = rotate(uv, 1.);
        sine_acc = rotate(sine_acc, 1.);
        vec2 layer = uv * scale + float(j) + sine_acc - t;
        sine_acc += sin(layer);
        res += (.5 + .5 * cos(layer)) / scale;
        scale *= (1.2);
    }
    return res.x + res.y;
}

void main() {
    // centered coordinates; zoom replaces Paper's sizing system
    vec2 shape_uv = (qt_TexCoord0 - .5) * zoom;
    shape_uv *= .13;

    float t = .5 * time;

    float noise = neuroShape(shape_uv, t);

    noise = (1. + brightness) * noise * noise;
    noise = pow(noise, .7 + 6. * contrast);
    noise = min(1.4, noise);

    float blend = smoothstep(0.7, 1.4, noise);

    vec4 frontC = colorFront;
    frontC.rgb *= frontC.a;
    vec4 midC = colorMid;
    midC.rgb *= midC.a;
    vec4 blendFront = mix(midC, frontC, blend);

    float safeNoise = max(noise, 0.0);
    vec3 color = blendFront.rgb * safeNoise;
    float opacity = clamp(blendFront.a * safeNoise, 0., 1.);

    vec3 bgColor = colorBack.rgb * colorBack.a;
    color = color + bgColor * (1. - opacity);
    opacity = opacity + colorBack.a * (1. - opacity);

    // STAND-IN for colorBandingFix: tiny dither to hide gradient banding
    float d = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - .5;
    color += d / 256. * opacity;

    fragColor = vec4(color, opacity) * qt_Opacity;
}
