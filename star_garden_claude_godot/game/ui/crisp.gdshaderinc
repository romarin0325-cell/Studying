// fragment() 안에서 포함한다. UV와 TEXTURE를 읽어 crisp_out에 원본 색(곱하지 않은 알파)을 담는다.
// 먼저 crisp_kit.gdshaderinc를 셰이더 맨 위에서 포함해야 한다.
vec4 crisp_out;
{
	vec2 cr_at=UV/TEXTURE_PIXEL_SIZE-.5;
	ivec2 cr_o=ivec2(floor(cr_at));
	vec2 cr_p=cr_at-vec2(cr_o);
	ivec2 cr_top=ivec2(round(1./TEXTURE_PIXEL_SIZE))-1;
	#define CRISP(X,Y) crisp_in(texelFetch(TEXTURE,clamp(cr_o+ivec2(X,Y),ivec2(0),cr_top),0))
	vec4 cb=CRISP(0,-1);
	vec4 cc=CRISP(1,-1);
	vec4 ce=CRISP(-1,0);
	vec4 cf=CRISP(0,0);
	vec4 cg=CRISP(1,0);
	vec4 ch=CRISP(2,0);
	vec4 ci=CRISP(-1,1);
	vec4 cj=CRISP(0,1);
	vec4 ck=CRISP(1,1);
	vec4 cl=CRISP(2,1);
	vec4 cn=CRISP(0,2);
	vec4 co=CRISP(1,2);
	float lb=crisp_luma(cb),lc=crisp_luma(cc),le=crisp_luma(ce),lf=crisp_luma(cf),lg=crisp_luma(cg),lh=crisp_luma(ch);
	float li=crisp_luma(ci),lj=crisp_luma(cj),lk=crisp_luma(ck),ll=crisp_luma(cl),ln=crisp_luma(cn),lo=crisp_luma(co);
	vec2 dir=vec2(0.);
	float len=0.;
	crisp_edge(dir,len,(1.-cr_p.x)*(1.-cr_p.y),vec4(lb,le,lf,lg),lj);
	crisp_edge(dir,len,cr_p.x*(1.-cr_p.y),vec4(lc,lf,lg,lh),lk);
	crisp_edge(dir,len,(1.-cr_p.x)*cr_p.y,vec4(lf,li,lj,lk),ln);
	crisp_edge(dir,len,cr_p.x*cr_p.y,vec4(lg,lj,lk,ll),lo);
	float cr_r=dot(dir,dir);
	dir=cr_r<.00003 ? vec2(1.,0.) : dir/sqrt(cr_r);
	len*=.5;
	len*=len;
	float stretch=1./max(abs(dir.x),abs(dir.y));
	vec2 len2=vec2(1.+(stretch-1.)*len,1.-.5*len);
	float lob=.5-.29*len;
	vec4 sum=vec4(0.);
	float total=0.;
	crisp_tap(sum,total,vec2(0.,-1.)-cr_p,dir,len2,lob,cb);
	crisp_tap(sum,total,vec2(1.,-1.)-cr_p,dir,len2,lob,cc);
	crisp_tap(sum,total,vec2(-1.,0.)-cr_p,dir,len2,lob,ce);
	crisp_tap(sum,total,-cr_p,dir,len2,lob,cf);
	crisp_tap(sum,total,vec2(1.,0.)-cr_p,dir,len2,lob,cg);
	crisp_tap(sum,total,vec2(2.,0.)-cr_p,dir,len2,lob,ch);
	crisp_tap(sum,total,vec2(-1.,1.)-cr_p,dir,len2,lob,ci);
	crisp_tap(sum,total,vec2(0.,1.)-cr_p,dir,len2,lob,cj);
	crisp_tap(sum,total,vec2(1.,1.)-cr_p,dir,len2,lob,ck);
	crisp_tap(sum,total,vec2(2.,1.)-cr_p,dir,len2,lob,cl);
	crisp_tap(sum,total,vec2(0.,2.)-cr_p,dir,len2,lob,cn);
	crisp_tap(sum,total,vec2(1.,2.)-cr_p,dir,len2,lob,co);
	vec4 cr_c=sum/total;
	// 둘레 평균과의 차이를 조금 더해 선을 세우고, 가까운 네 점의 범위를 넘지 않게 해 번쩍이는 테두리를 막는다.
	vec4 mean=(cb+cc+ce+ch+ci+cl+cn+co)*.0625+(cf+cg+cj+ck)*.125;
	cr_c=clamp(cr_c+(cr_c-mean)*.22,min(min(cf,cg),min(cj,ck)),max(max(cf,cg),max(cj,ck)));
	crisp_out=vec4(cr_c.rgb/max(cr_c.a,.0004),cr_c.a);
	crisp_out.rgb*=crisp_out.rgb;
	#undef CRISP
}
