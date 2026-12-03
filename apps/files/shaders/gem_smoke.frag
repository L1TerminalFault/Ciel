/* Ported to Qt from Paper Shaders (gem-smoke)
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
    vec4 color5;
    vec4 colorBack;
    vec4 colorInner;
    float colorsCount;

    float time;
    float innerDistortion;
    float outerDistortion;
    float outerGlow;
    float innerGlow;
    float offset;
    float angle;
    float size;
    float zoom;
    float drift;
    float boxW;
    float boxH;
    float bevel;
    float bend;
};

#define PI 3.14159265358979323846

vec2 rotate(vec2 uv, float th) {
    return mat2(cos(th), sin(th), -sin(th), cos(th)) * uv;
}

float sst(float a, float b, float x) {
    return smoothstep(a, b, x);
}

// signed distance to a rounded box (negative inside)
float sdRoundBox(vec2 p, vec2 center, vec2 halfSize, float r) {
    r = min(r, min(halfSize.x, halfSize.y));
    vec2 q = abs(p - center) - halfSize + r;
    return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r;
}
float folderSdf(vec2 p, float w, float h) {
    float r = 0.10 * min(w, h);
    float dFront = sdRoundBox(p, vec2(0.5 * w, 0.61 * h),   vec2(0.5 * w, 0.39 * h),   r);
    float dTop   = sdRoundBox(p, vec2(0.5 * w, 0.21 * h),   vec2(0.5 * w, 0.09 * h),   r);
    float dTab   = sdRoundBox(p, vec2(0.215 * w, 0.15 * h), vec2(0.215 * w, 0.15 * h), r);
    return min(dFront, min(dTop, dTab));
}

void main() {
    vec4 colors[6] = vec4[6](color0, color1, color2, color3, color4, color5);

    // ---- folder outline as a distance field (pixels) ----
    float w = boxW;
    float h = boxH;
    vec2 p = vec2(qt_TexCoord0.x * w, qt_TexCoord0.y * h);
    float sdf = folderSdf(p, w, h);

    // direction the nearest edge faces (outward normal)
    vec2 ex = vec2(1.0, 0.0);
    vec2 ey = vec2(0.0, 1.0);
    vec2 grad = vec2(folderSdf(p + ex, w, h) - folderSdf(p - ex, w, h),
                     folderSdf(p + ey, w, h) - folderSdf(p - ey, w, h));
    vec2 nrm = grad / max(length(grad), 1e-4);
    float imgAlpha = 1.0;   // the QML mask already clips to the real folder outline
                            
    // dome: 0 at the edge, 1 at the deepest point, smooth in between
    float depth = clamp(-sdf / (0.36 * h), 0., 1.);
    float roundness = pow(1. - (1. - depth) * (1. - depth), bevel);
    float edge = pow(1. - roundness, 1.6);
    // ---- smoke coordinates ----
    vec2 objUV = qt_TexCoord0 - .5;
    objUV.x *= w / h;
    objUV *= zoom;

    vec2 smokeUV = rotate(objUV, angle * PI / 180.);
    smokeUV *= size <= 1. ? mix(4., 1., size) : 1. / size;

    // slow wander so the glow travels toward the edges
    smokeUV += drift * vec2(sin(time * 0.21), cos(time * 0.17));
    smokeUV += nrm * edge * bend;          
    vec2 innerUV = smokeUV;
    vec2 outerUV = smokeUV;

    innerUV.y += innerDistortion * (1. - sst(0., 1., length(.4 * innerUV)));
    innerUV.y -= .4 * innerDistortion;
    innerUV.y += .7 * offset * roundness;

    outerUV.y += outerDistortion * (1. - sst(0., 1., length(.4 * outerUV)));
    outerUV.y -= .4 * outerDistortion;

    float innerSwirl = innerDistortion * roundness;
    float outerSwirl = outerDistortion;

    for (int i = 1; i < 5; i++) {
        float fi = float(i);
        // each term has its own speed, so the pattern never repeats exactly
        float tx = time * (0.55 + 0.21 * fi);
        float ty = time * (0.47 + 0.17 * fi);

        float stretchIn = max(length(dFdx(innerUV)), length(dFdy(innerUV)));
        float sIn = innerSwirl / (1. + stretchIn * 8.);
        innerUV.x += sIn / fi * cos(tx + fi * 2.9 * innerUV.y);
        innerUV.y += sIn / fi * cos(ty + fi * 1.5 * innerUV.x);

        float stretchOut = max(length(dFdx(outerUV)), length(dFdy(outerUV)));
        float sOut = outerSwirl / (1. + stretchOut * 8.);
        outerUV.x += sOut / fi * cos(tx + fi * 2.9 * outerUV.y);
        outerUV.y += sOut / fi * cos(ty + fi * 1.5 * outerUV.x);
    }

    float innerShape = exp(-1.5 * dot(innerUV, innerUV));
    float outerShape = exp(-1.5 * dot(outerUV, outerUV));

    innerShape *= (.01 + .99 * innerGlow) * imgAlpha;
    outerShape *= pow(outerGlow, 2.) * (1. - imgAlpha);

    float mixer = clamp(innerShape + outerShape, 0.0, 1.0) * max(colorsCount - 1.0, 0.0);
    vec4 gradient = colors[0];
    gradient.rgb *= gradient.a;

    float smokeMask = sst(0.0, 1.0, clamp((innerShape + outerShape) * 2.0, 0.0, 1.0));
    for (int i = 1; i < 6; i++) {
        if (i >= int(colorsCount)) break;
        float m = sst(0.0, 1.0, clamp(mixer - float(i - 1), 0.0, 1.0));
        vec4 c = colors[i];
        c.rgb *= c.a;
        gradient = mix(gradient, c, m);
    }
    vec3 color = gradient.rgb * smokeMask;
    float opacity = gradient.a * smokeMask;

    float innerOpacity = colorInner.a * imgAlpha;
    color += colorInner.rgb * innerOpacity * (1.0 - opacity);
    opacity += innerOpacity * (1.0 - opacity);

    vec3 backColor = colorBack.rgb * colorBack.a;
    color += backColor * (1.0 - opacity);
    opacity += colorBack.a * (1.0 - opacity);

    fragColor = vec4(color, opacity) * qt_Opacity;
}
