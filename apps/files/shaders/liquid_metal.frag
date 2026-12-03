/* Ported to Qt from Paper Shaders (liquid-metal)
- https://github.com/paper-design/shaders
- Copyright Lost Coast Labs, Inc. (http://paper.design)
- snoise: Ashima Arts / Stefan Gustavson (MIT)
- Check the package LICENSE before shipping. */
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec4 colorBack;
    vec4 colorTint;

    float time;
    float softness;
    float repetition;
    float shiftRed;
    float shiftBlue;
    float distortion;
    float contour;
    float angle;
    float boxW;
    float boxH;
    float bevel;
    float upward;
};

#define PI 3.14159265358979323846

// STAND-IN for rotation2 from shader-utils.js
vec2 rotate(vec2 uv, float th) {
    return mat2(cos(th), sin(th), -sin(th), cos(th)) * uv;
}

// STAND-IN for simplexNoise from shader-utils.js (Ashima / Gustavson, MIT)
vec3 permute(vec3 x) { return mod(((x * 34.0) + 1.0) * x, 289.0); }
float snoise(vec2 v) {
    const vec4 C = vec4(0.211324865405187, 0.366025403784439,
                        -0.577350269189626, 0.024390243902439);
    vec2 i  = floor(v + dot(v, C.yy));
    vec2 x0 = v - i + dot(i, C.xx);
    vec2 i1 = (x0.x > x0.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
    vec4 x12 = x0.xyxy + C.xxzz;
    x12.xy -= i1;
    i = mod(i, 289.0);
    vec3 p = permute(permute(i.y + vec3(0.0, i1.y, 1.0)) + i.x + vec3(0.0, i1.x, 1.0));
    vec3 m = max(0.5 - vec3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
    m = m * m;
    m = m * m;
    vec3 x = 2.0 * fract(p * C.www) - 1.0;
    vec3 h = abs(x) - 0.5;
    vec3 ox = floor(x + 0.5);
    vec3 a0 = x - ox;
    m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
    vec3 g;
    g.x  = a0.x * x0.x + h.x * x0.y;
    g.yz = a0.yz * x12.xz + h.yz * x12.yw;
    return 130.0 * dot(m, g);
}

// signed distance to a rounded box (negative inside)
float sdRoundBox(vec2 p, vec2 center, vec2 halfSize, float r) {
    r = min(r, min(halfSize.x, halfSize.y));
    vec2 q = abs(p - center) - halfSize + r;
    return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r;
}

float getColorChanges(float c1, float c2, float stripe_p, vec3 w, float blur, float bump, float tint) {
    float ch = mix(c2, c1, smoothstep(.0, 2. * blur, stripe_p));

    float border = w[0];
    ch = mix(ch, c2, smoothstep(border, border + 2. * blur, stripe_p));

    bump = smoothstep(.2, .8, bump);   // image-mode branch
    border = w[0] + .4 * (1. - bump) * w[1];
    ch = mix(ch, c1, smoothstep(border, border + 2. * blur, stripe_p));

    border = w[0] + .5 * (1. - bump) * w[1];
    ch = mix(ch, c2, smoothstep(border, border + 2. * blur, stripe_p));

    border = w[0] + w[1];
    ch = mix(ch, c1, smoothstep(border, border + 2. * blur, stripe_p));

    float gradient_t = (stripe_p - w[0] - w[1]) / w[2];
    float gradient = mix(c1, c2, smoothstep(0., 1., gradient_t));
    ch = mix(ch, gradient, smoothstep(border, border + .5 * blur, stripe_p));

    // tint applied with color burn blending
    ch = mix(ch, 1. - min(1., (1. - ch) / max(tint, 0.0001)), colorTint.a);
    return ch;
}

void main() {
    float w = max(boxW, 1.0);
    float h = max(boxH, 1.0);

    const float firstFrameOffset = 2.8;
    float t = .3 * (time + firstFrameOffset);

    // ---- folder outline -> bevel dome -> "edge" (1 at the border, 0 deep inside) ----
    vec2 p = vec2(qt_TexCoord0.x * w, qt_TexCoord0.y * h);
    float r = 0.10 * min(w, h);
    float dFront = sdRoundBox(p, vec2(0.5 * w, 0.61 * h),   vec2(0.5 * w, 0.39 * h),   r);
    float dTop   = sdRoundBox(p, vec2(0.5 * w, 0.21 * h),   vec2(0.5 * w, 0.09 * h),   r);
    float dTab   = sdRoundBox(p, vec2(0.215 * w, 0.15 * h), vec2(0.215 * w, 0.15 * h), r);
    float sdf = min(dFront, min(dTop, dTab));

    float depth = clamp(-sdf / (0.36 * h), 0., 1.);
    float roundness = pow(1. - (1. - depth) * (1. - depth), bevel);

    float edge = pow(1. - roundness, 1.6);
    edge *= smoothstep(0.0, 0.4, contour);          // contour range 1: edge hardness

    // ---- uv (y up, as in Paper's object-space branch) ----
    vec2 uv = vec2(qt_TexCoord0.x, 1. - qt_TexCoord0.y);
    float cycleWidth = repetition;

    vec2 rotatedUV = uv - vec2(.5);
    float ang = (-angle + 70.) * PI / 180.;
    float cosA = cos(ang);
    float sinA = sin(ang);
    rotatedUV = vec2(rotatedUV.x * cosA - rotatedUV.y * sinA,
                     rotatedUV.x * sinA + rotatedUV.y * cosA) + vec2(.5);

    // aspect correction, as in Paper's full-fill branch
    float ratio = w / h;
    vec2 c = uv - .5;
    if (ratio > 1.) c.y /= ratio; else c.x *= ratio;
    uv = c + .5;

    float opacity = 1.;   // the QML mask already clips to the folder outline

    float diagBLtoTR = rotatedUV.x - rotatedUV.y;
    float diagTLtoBR = rotatedUV.x + rotatedUV.y;

    vec3 color1 = vec3(.98, 0.98, 1.);
    vec3 color2 = vec3(.1, .1, .1 + .1 * smoothstep(.7, 1.3, diagTLtoBR));

    vec2 grad_uv = uv - .5;

    float dist = length(grad_uv + vec2(0., .2 * diagBLtoTR));
    vec2 sideSweepUV = rotate(grad_uv, (-angle * PI) / 180.0);
    // Passing stripe sweeping across toward the side rather than scaling into a 45-deg center
    float direction = sideSweepUV.x + 0.35 * sideSweepUV.y;

    float bump = pow(1.8 * dist, 1.2);
    bump = 1. - bump;
    bump *= pow(max(uv.y, 0.0001), .3);

    float thin_strip_1_ratio = .12 / max(cycleWidth, 0.001) * (1. - .4 * bump);
    float thin_strip_2_ratio = .07 / max(cycleWidth, 0.001) * (1. + .4 * bump);
    float wide_strip_ratio = (1. - thin_strip_1_ratio - thin_strip_2_ratio);

    float thin_strip_1_width = cycleWidth * thin_strip_1_ratio;
    float thin_strip_2_width = cycleWidth * thin_strip_2_ratio;

    // time that speeds up and slows down a little, but never runs backward
    float tm = t + 0.35 * sin(t * 0.7) + 0.2 * sin(t * 1.9 + 1.3);

    // noise that wanders in a loop instead of drifting one way
    vec2 wander = vec2(sin(t * 0.31), cos(t * 0.23)) * 1.2;
    float noise = snoise(uv * 1.1 + wander + vec2(0., -t * 0.5))
                + 0.5 * snoise(uv * 2.3 - wander * 0.7 + vec2(t * 0.2, 0.));
    noise *= 0.67;

    edge += (1. - edge) * distortion * noise;

    direction += 0.25 * noise;
    direction -= 1.2 * noise * edge * (1.0 - edge);
    // contour range 2: warps the stripe direction along the edges
    direction *= mix(1., 1. - 0.5 * edge, smoothstep(.5, 1., contour));
    direction -= 1.2 * edge * smoothstep(.5, 1., contour);
    direction += .2 * pow(contour, 4.) * (1.0 - smoothstep(0., 1., edge));

    bump *= clamp(pow(max(uv.y, 0.0001), .1), .3, 1.);
    direction *= (.35 + .65 * (1.0 - 0.5 * edge));

    direction += .12 * (smoothstep(.1, .2, uv.y) * (1.0 - smoothstep(.2, .4, uv.y)));
    direction += .03 * (smoothstep(.1, .2, 1. - uv.y) * (1.0 - smoothstep(.2, .4, 1. - uv.y)));

    direction += upward * uv.y;     // tilts the stripes so they travel up/sideways across the folder
    direction *= cycleWidth;
    direction -= tm;                // passes smoothly toward the side over time

    float colorDispersion = clamp(1. - bump, 0., 1.);
    float dispersionRed = colorDispersion;
    dispersionRed += .03 * bump * noise;
    dispersionRed += 5. * (smoothstep(-.1, .2, uv.y) * (1.0 - smoothstep(.1, .5, uv.y))) * (smoothstep(.4, .6, bump) * (1.0 - smoothstep(.4, 1., bump)));
    dispersionRed -= diagBLtoTR;

    float dispersionBlue = colorDispersion;
    dispersionBlue *= 1.3;
    dispersionBlue += (smoothstep(0., .4, uv.y) * (1.0 - smoothstep(.1, .8, uv.y))) * (smoothstep(.4, .6, bump) * (1.0 - smoothstep(.4, .8, bump)));
    dispersionBlue -= .2 * edge;

    dispersionRed *= (shiftRed / 20.);
    dispersionBlue *= (shiftBlue / 20.);

    // blur (image-mode branch)
    float soft = 0.05 * softness;
    float blur = soft + .5 * smoothstep(1., 10., repetition) * smoothstep(.0, 1., edge);
    float smallCanvasT = 1.0 - smoothstep(100., 500., min(w, h));
    blur += smallCanvasT * smoothstep(.0, 1., edge);
    float rExtraBlur = soft * (0.05 + .1 * (shiftRed / 20.) * bump);
    float gExtraBlur = soft * 0.05 / max(0.001, abs(1. - diagBLtoTR));

    vec3 wv = vec3(thin_strip_1_width, thin_strip_2_width, wide_strip_ratio);
    wv[1] -= .02 * smoothstep(.0, 1., edge + bump);

    float stripe_r = fract(direction + dispersionRed);
    float rr = getColorChanges(color1.r, color2.r, stripe_r, wv, blur + fwidth(stripe_r) + rExtraBlur, bump, colorTint.r);
    float stripe_g = fract(direction);
    float gg = getColorChanges(color1.g, color2.g, stripe_g, wv, blur + fwidth(stripe_g) + gExtraBlur, bump, colorTint.g);
    float stripe_b = fract(direction - dispersionBlue);
    float bb = getColorChanges(color1.b, color2.b, stripe_b, wv, blur + fwidth(stripe_b), bump, colorTint.b);

    vec3 color = vec3(rr, gg, bb);
    color *= opacity;

    vec3 bgColor = colorBack.rgb * colorBack.a;
    color = color + bgColor * (1. - opacity);
    opacity = opacity + colorBack.a * (1. - opacity);

    // STAND-IN for colorBandingFix: tiny dither
    float d = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - .5;
    color += d / 256. * opacity;

    fragColor = vec4(color, opacity) * qt_Opacity;
}
