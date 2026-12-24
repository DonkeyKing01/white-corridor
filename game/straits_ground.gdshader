shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool sea;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float n(vec2 q){return texture(grain,q).r;}
float band(float d,float w){return 1.-smoothstep(w,w+max(.045,fwidth(d)),abs(d));}
void fragment(){
	vec2 q=p.xz;
	float large=n(q*.014);
	float grit=n(q*.35)*.68+n(q*2.43)*.32;
	if(sea){
		float sand=UV.x+(large-.5)*3.1;
		vec3 green=mix(vec3(.064,.124,.046),vec3(.263,.292,.096),large);
		vec3 coast=mix(vec3(.35,.253,.137),vec3(.73,.601,.378),grit);
		vec3 dry=mix(coast,green,smoothstep(10.,26.,sand+10.*(grit-.5)));
		float road=1.-smoothstep(3.2,5.6,UV.y+(grit-.5)*2.);
		dry=mix(dry,vec3(.364,.243,.155),road*smoothstep(13.,30.,sand));
		ALBEDO=dry*(.63+.67*grit)*mix(.62,1.,smoothstep(-.3,5.,sand));
		ROUGHNESS=.91;
	}else{
		vec2 cell=abs(mod(q+vec2(48.,51.),vec2(96.,102.))-vec2(48.,51.));
		float d=min(cell.x,cell.y);
		float along=cell.x<cell.y?q.y:q.x;
		float ash=n(q*.08);
		vec3 asphalt=mix(vec3(.066,.073,.071),vec3(.142,.144,.136),grit);
		vec3 concrete=mix(vec3(.106,.108,.098),vec3(.239,.226,.184),grit);
		vec2 seam=abs(fract(q*.56)-.5);
		concrete*=.86+.14*smoothstep(.0,.035,min(seam.x,seam.y));
		vec3 col=mix(asphalt,concrete,smoothstep(7.,7.22,d));
		float alley=min(abs(cell.x-48.),abs(cell.y-51.));
		col=mix(col,asphalt*1.11,(1.-smoothstep(3.86,4.25,alley))*smoothstep(7.,10.,d));
		col=mix(col,vec3(.48,.104,.057),band(d-7.1,.124)*smoothstep(9.,13.,max(cell.x,cell.y)));
		float edge=band(d-6.43,.095);
		float divider=band(d-.21,.067)*step(.33,fract(along*.135));
		float straight=smoothstep(9.,10.,max(cell.x,cell.y));
		col=mix(col,vec3(.77,.552,.144),divider*straight);
		float crossing=band(max(cell.x,cell.y)-8.5,1.22)*step(.36,fract(d*.92))*(1.-step(6.5,d));
		col=mix(col,vec3(.698,.681,.552),max(edge*straight,crossing)*(.41+.54*grit));
		// Old town diagonals break up the rectilinear blocks.
		vec2 v=vec2(96.,-102.);
		vec2 dv=q-vec2(sign(q.x)*288.,0.);
		float diag=length(dv-v*clamp(dot(dv,v)/dot(v,v),-1.,1.));
		vec3 cut=mix(asphalt,vec3(.82,.66,.16),band(diag-.21,.08));
		cut=mix(cut,vec3(.75,.72,.56),band(diag-6.55,.1));
		col=mix(col,cut,(1.-smoothstep(7.,7.35,diag))*smoothstep(5.,9.,d));
		// The civic axis has a broad carriageway and two planted forecourts.
		vec2 loc=q*vec2(q.y>0.?1.:-1.)-vec2(-96.,102.);
		vec2 pl=abs(loc);
		if(loc.x>66. && loc.x<267. && pl.y<11.){
			float curb=band(pl.y-10.4,.13);
			float paint=step(.41,fract(loc.x/6.))*band(pl.y-5.,.09);
			vec3 way=mix(asphalt,vec3(.72,.7,.61),max(curb,paint));
			way=mix(way,vec3(.75,.46,.063),band(pl.y-.28,.09));
			col=mix(col,way,smoothstep(7.,9.,cell.x));
		}
		float bounds=max(pl.x-67.,pl.y-65.);
		if(bounds<.8){
			vec3 lawn=mix(vec3(.044,.12,.046),vec3(.19,.29,.093),large)*(.75+grit*.5);
			vec3 yard=mix(lawn,concrete*1.41,1.-smoothstep(7.9,8.,min(pl.y,abs(loc.x-36.))));
			if(q.y<0.)yard=mix(concrete*1.24,yard,.29);
			col=mix(col,yard,1.-smoothstep(-.05,.05,bounds));
			vec3 stripe=mix(vec3(.02,.37,.29),vec3(.68,.92,.78),step(.55,fract((q.x+q.y)*.54)));
			col=mix(col,stripe,band(bounds,.72));
		}
		ALBEDO=col*(.65+.47*ash+.28*large);
		ROUGHNESS=.45+grit*.39;
	}
}
