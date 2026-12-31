#version 300 es

// Color correction screen shader
// Adjusted for natural color pop without crushing dark grays
precision mediump float;
in vec2 v_texcoord;
uniform sampler2D tex;

layout(location = 0) out vec4 fragColor;

// Saturation adjustment factor (1.0 = neutral/normal, 1.20 = +20% vibrance matching i3wm vibrant-cli)
const float SATURATION = 1.20;

// Gamma adjustment factor (0.90 matches i3wm xgamma -gamma 0.9 to counter 85Hz TN washout)
const float GAMMA = 0.90;
const float INV_GAMMA = 1.0 / GAMMA;

// Rec. 709 luminance coefficients
const vec3 LUMA_COEFF = vec3(0.2126, 0.7152, 0.0722);

void main() {
    vec4 pixColor = texture(tex, v_texcoord);

    // 1. Mild saturation boost (avoids oversaturation)
    float luma = dot(pixColor.rgb, LUMA_COEFF);
    pixColor.rgb = mix(vec3(luma), pixColor.rgb, SATURATION);

    // 2. Subtle gamma adjustment (deepens contrast gently while preserving shadow midtones)
    pixColor.rgb = pow(clamp(pixColor.rgb, 0.0, 1.0), vec3(INV_GAMMA));

    fragColor = pixColor;
}
