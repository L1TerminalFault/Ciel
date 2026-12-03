#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    vec4 surfaceColor;
    vec4 gradientTop;
    vec4 gradientBottom;
    float useGradient;
    vec4 borderColor;
    float borderWidth;
    float r;
    float p;
    float aa;
    vec4 cornerControl;
};

float superellipseNorm(vec2 v, float exp) {
    vec2 absV = abs(v);
    return pow(pow(absV.x, exp) + pow(absV.y, exp), 1.0 / exp);
}

void main() {
    vec2 size = vec2(itemWidth, itemHeight);
    vec2 halfSize = size * 0.5;
    vec2 pixelPos = qt_TexCoord0 * size;
    
    bool isLeft = (pixelPos.x < halfSize.x);
    bool isTop  = (pixelPos.y < halfSize.y);
    
    float enabled;
    if (isTop) {
        enabled = isLeft ? cornerControl.x : cornerControl.y;
    } else {
        enabled = isLeft ? cornerControl.z : cornerControl.w;
    }

    vec2 pos = abs(pixelPos - halfSize);

    float actualRadius = r * enabled;
    float cornerRadius = clamp(actualRadius, 0.0, min(halfSize.x, halfSize.y));
    
    vec2 cornerBox = halfSize - vec2(cornerRadius);
    vec2 d = pos - cornerBox;

    float dist;
    if (d.x > 0.0 && d.y > 0.0) {
        dist = superellipseNorm(d, p) - cornerRadius;
    } else {
        dist = max(d.x, d.y) - cornerRadius;
    }

    float delta = fwidth(dist);
    float outerAlpha = clamp(0.5 - dist / max(delta, 0.001), 0.0, 1.0);

    float t = clamp(qt_TexCoord0.y, 0.0, 1.0);
    vec4 fillColor = mix(surfaceColor, mix(gradientTop, gradientBottom, t), useGradient);

    vec4 finalColor;
    if (borderWidth > 0.0) {
        float innerDist = dist + borderWidth;
        float borderDelta = fwidth(innerDist);
        float innerAlpha = clamp(0.5 - innerDist / max(borderDelta, 0.001), 0.0, 1.0);
        finalColor = mix(borderColor, fillColor, innerAlpha);
    } else {
        finalColor = fillColor;
    }

    float combinedAlpha = outerAlpha * finalColor.a * qt_Opacity;
    fragColor = vec4(finalColor.rgb * combinedAlpha, combinedAlpha);
}
