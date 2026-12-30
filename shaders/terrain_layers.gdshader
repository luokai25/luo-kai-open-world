shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 grass_color : source_color = vec4(0.19,0.29,0.16,1.0);
uniform vec4 rock_color : source_color = vec4(0.30,0.31,0.30,1.0);
uniform vec4 moss_color : source_color = vec4(0.10,0.22,0.12,1.0);
uniform vec4 snow_color : source_color = vec4(0.78,0.82,0.84,1.0);
uniform float texture_scale = 7.0;
varying float terrain_height;
varying float terrain_slope;
float hash21(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){terrain_height=VERTEX.y;terrain_slope=1.0-NORMAL.y;}
void fragment(){
 float n=noise2(UV*texture_scale)*0.65+noise2(UV*texture_scale*2.7)*0.35;
 float rock=smoothstep(0.20,0.60,terrain_slope+n*0.16);
 float moss=(1.0-rock)*smoothstep(0.48,0.78,n);
 float snow=smoothstep(7.0,12.5,terrain_height+n*2.0)*(1.0-smoothstep(0.28,0.68,terrain_slope));
 vec3 base=mix(grass_color.rgb,rock_color.rgb,rock); base=mix(base,moss_color.rgb,moss*0.62); base=mix(base,snow_color.rgb,snow);
 ALBEDO=base*(0.91+n*0.12); ROUGHNESS=mix(0.96,0.78,rock); METALLIC=0.0;
}
