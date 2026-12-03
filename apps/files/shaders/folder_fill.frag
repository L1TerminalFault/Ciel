/* Ported to Qt from Paper Shaders (static-mesh-gradient)
 * https://github.com/paper-design/shaders
 * Copyright Lost Coast Labs, Inc. (http://paper.design)
 * Check the package LICENSE before shipping. */
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec4 color0;
    vec4 color1;
    vec4 color2;
    vec4 color3;
    vec4 color4;
    float colorsCount;

    float time;
    float positions;
    float waveX;
    float waveXShift;
    float waveY;
    float waveYShift;
    float mixing;
    float grainMixer;
    float grainOverlay;
};

#define PI 3.14159265358979323846
#define TWO_PI 6.28318530718

vec2 rotate(vec2 uv, float th) {
    return mat2(cos(th), sin(th), -sin(th), cos(th)) * uv;
}

// STAND-IN: replace with proceduralHash21 from shader-utils.js
float hash21(vec2 p) {
    p = 17.0 * fract(p * vec2(.3183099, .3678794));
    p += dot(p, p.yx + 19.19);
    return fract(p.x * p.y);
}

float valueNoise(vec2 st) {
    vec2 i = floor(st);
    vec2 f = fract(st);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    vec2 u = f * f * (3.0 - 2.0 * f);
    float x1 = mix(a, b, u.x);
    float x2 = mix(c, d, u.x);
    return mix(x1, x2, u.y);
}

float noise(vec2 n, vec2 seedOffset) {
    return valueNoise(n + seedOffset);
}

vec2 getPosition(int i, float t) {
    float a = float(i) * .37;
    float b = .6 + mod(float(i), 3.) * .3;
    float c = .8 + mod(float(i + 1), 4.) * 0.25;

    float x = sin(t * b + a);
    float y = cos(t * c + a * 1.5);

    return .5 + .5 * vec2(x, y);
}

void main() {
    vec4 colors[5] = vec4[5](color0, color1, color2, color3, color4);

    vec2 uv = qt_TexCoord0;
    vec2 grainUV = uv * 1000.;

    float mixerGrain = 0.;
    if (grainMixer > 0.) {
        mixerGrain = .4 * grainMixer * (noise(grainUV, vec2(0.)) - .5);
    }

    float radius = smoothstep(0., 1., length(uv - .5));
    float center = 1. - radius;
    for (float i = 1.; i <= 2.; i++) {
        uv.x += waveX * center / i * cos(TWO_PI * waveXShift + i * 2. * smoothstep(.0, 1., uv.y));
        uv.y += waveY * center / i * cos(TWO_PI * waveYShift + i * 2. * smoothstep(.0, 1., uv.x));
    }

    vec3 color = vec3(0.);
    float opacity = 0.;
    float totalWeight = 0.;
    float positionSeed = 25. + .33 * positions + time * 0.2;   // time added for drift

    float m = clamp(mixing, 0., 1.);
    float mixingValue = m < .2 ? -2. * pow(1. - m / .2, 2.)
        : m < .75 ? pow((m - .2) / .55, .6)
        : 1. + 2. * pow((m - .75) / .25, 1.5);
    float mix_ = pow(clamp(mixingValue, 0., 1.), .7);
    float power = mix(2., 1., mix_);
    float flatten = 1. / pow(max(mixingValue, 1.), 2.);
    float sharpen = exp2(3. * max(-mixingValue, 0.));

    float weights[5];
    float maxWeight = 1e-20;
    for (int i = 0; i < 5; i++) {
        if (i >= int(colorsCount)) break;

        vec2 pos = getPosition(i, positionSeed) + mixerGrain;
        float dist = pow(length(uv - pos), power);

        float w = 1. / (dist + 1e-3);
        float baseSharpness = mix(.0, 8., clamp(w, 0., 1.));
        float sharpness = mix(baseSharpness, 1., mix_);
        w = pow(w, sharpness * flatten);
        weights[i] = w;
        maxWeight = max(maxWeight, w);
    }

    for (int i = 0; i < 5; i++) {
        if (i >= int(colorsCount)) break;

        float w = weights[i];
        if (sharpen > 1.) {
            w = pow(w / maxWeight, sharpen);
        }
        color += colors[i].rgb * colors[i].a * w;
        opacity += colors[i].a * w;
        totalWeight += w;
    }

    color /= max(1e-4, totalWeight);
    opacity /= max(1e-4, totalWeight);

    if (grainOverlay > 0.) {
        float g = valueNoise(rotate(grainUV, 1.) + vec2(3.));
        g = mix(g, valueNoise(rotate(grainUV, 2.) + vec2(-1.)), .5);
        g = pow(g, 1.3);

        float gV = g * 2. - 1.;
        vec3 gColor = vec3(step(0., gV));
        float gStrength = (grainOverlay <= 1. ? grainOverlay : sqrt(grainOverlay)) * abs(gV);
        gStrength = pow(gStrength, .8);
        color = mix(color, gColor, min(1., .35 * gStrength));

        opacity += .5 * gStrength;
    }
    opacity = clamp(opacity, 0., 1.);

    fragColor = vec4(color * opacity, opacity) * qt_Opacity;
}
