#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 crop;
    vec2 pixels;
} ubuf;
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 offset = ceil(ubuf.pixels * (1. - ubuf.crop) / 2. - .01) / ubuf.pixels;
    float shade = .4 * max(0., 1. - qt_TexCoord0.x * 1728. / 788.);
    vec4 color = texture(source, offset + qt_TexCoord0 * ubuf.crop);
    color = vec4(color.rgb * (1. - shade), mix(color.a, 1., shade)) * ubuf.qt_Opacity;
    float noise = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(.06711056, .00583715)))) - .5;
    // Keep dithered RGB within the premultiplied-alpha range.
    fragColor = vec4(clamp(color.rgb + noise / 255., vec3(0.), vec3(color.a)), color.a);
}
