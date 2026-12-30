shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform vec4 shallow_color : source_color = vec4(0.10,0.32,0.34,0.82);
uniform vec4 deep_color : source_color = vec4(0.025,0.12,0.18,0.94);
uniform float wave_scale = 0.16;
void fragment(){ float w=sin(UV.x*38.0+TIME*1.2)*0.5+sin(UV.y*27.0-TIME*.8)*.5; ALBEDO=mix(shallow_color.rgb,deep_color.rgb,clamp(.5+w*.22,0.0,1.0)); ROUGHNESS=.19; METALLIC=.12; ALPHA=.82; NORMAL=normalize(vec3(dFdx(w)*wave_scale,1.0,dFdy(w)*wave_scale)); }
