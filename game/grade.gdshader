shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float damage=0.;
uniform float blackout=0.;
uniform float edge=0.31;
uniform float flash=0.;
uniform float pressure=0.;
uniform float pulse_side=0.;
float hash(vec2 p){
    vec3 q=fract(p.xyx*.1031);
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
void fragment(){
    vec3 col=textureLod(screen_texture,SCREEN_UV,0.).rgb;
    vec2 pos=SCREEN_UV*2.-1.;
    float border=pow(dot(pos,pos)*.64,1.62);
    float grey=dot(col,vec3(.299,.587,.114));
    col=mix(vec3(grey),col,.87);
    col=(col-.5)*1.075+.506;
    col+=vec3(-.01,.004,.013)*clamp(1.-grey*1.9,0.,1.);
    col+=vec3(.037,.017,-.012)*max(grey-.45,0.);
    col*=1.-edge*border;
    col+=vec3(.47,.045,.005)*damage*border;
    // Peripheral contrast and exposure recover smoothly after the brief flare.
    float pulse=clamp(pressure*(.22+.8*border)+pos.x*pulse_side*.47,0.,1.);
    col=mix(col,vec3(grey)*.71,.38*pulse);
    col+=vec3(1.,.72,.45)*flash*(1.-.37*border);
    col+=.032*(hash(FRAGCOORD.xy+floor(TIME*26.))-.5);
    COLOR=vec4(col*(1.-blackout),1.);
}
