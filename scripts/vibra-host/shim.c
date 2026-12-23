/* Recording stand-in for the N9 vibrator device and libsysinfo. No libc headers. */
typedef unsigned int u32; typedef unsigned short u16; typedef short s16; typedef unsigned char u8;
extern int *__errno_location(void);
static long sc(long n,long a,long b,long c,long d,long e,long f){
 register long r7 __asm__("r7")=n;register long r0 __asm__("r0")=a;register long r1 __asm__("r1")=b;
 register long r2 __asm__("r2")=c;register long r3 __asm__("r3")=d;register long r4 __asm__("r4")=e;register long r5 __asm__("r5")=f;
 __asm__ volatile("svc 0":"+r"(r0):"r"(r7),"r"(r1),"r"(r2),"r"(r3),"r"(r4),"r"(r5):"memory");return r0;}
static long ret(long r){if((unsigned long)r>-4096UL){*__errno_location()=-r;return -1;}return r;}
static int vfd=-1,lfd=-1,used; static char lb[16384]; static int ln;
static int eq(const char*a,const char*b){while(*a&&*a==*b)a++,b++;return *a==*b;}
static void s(const char*p){while(*p&&ln<16000)lb[ln++]=*p++;}
static void n(u32 v){char t[12];int i=0;do t[i++]='0'+v%10;while(v/=10);while(i)lb[ln++]=t[--i];}
static void h(u32 v,int d){while(d--)lb[ln++]="0123456789abcdef"[(v>>(4*d))&15];}
static void begin(const char*w){u32 ts[2];sc(263,1,(long)ts,0,0,0,0);ln=0;n(ts[0]);s(".");{u32 v=ts[1],k=100000000;while(k){lb[ln++]='0'+v/k%10;k/=10;}}s(" ");s(w);}
static void end(void){s("\n");if(lfd<0)lfd=sc(5,(long)"/log/events.txt",02001|0100,0600,0,0,0);sc(4,lfd,(long)lb,ln,0,0,0);}
int open(const char*p,int fl,int mode){
 if(eq(p,"/dev/input/vibra")){vfd=ret(sc(5,(long)"/dev/null",2,0,0,0,0));begin("open vibra flags ");h(fl,8);end();return vfd;}
 return ret(sc(5,(long)p,fl,mode,0,0,0));}
int close(int fd){if(fd==vfd&&fd>=0){begin("close vibra");end();vfd=-1;}return ret(sc(6,fd,0,0,0,0,0));}
int ioctl(int fd,unsigned long rq,void*a){
 if(fd!=vfd||fd<0)return ret(sc(54,fd,rq,(long)a,0,0,0));
 u32 nr=rq&0xff,sz=(rq>>16)&0x3fff;
 if(nr==0x80){ /* EVIOCSFF: struct ff_effect, 32-bit layout */
  u8*e=a;s16*id=(s16*)(e+2);u16 clen;u32 i;
  if(*id<0)*id=used++;
  begin("upload id=");n(*id);s(" type=0x");h(*(u16*)e,2);s(" dir=");n(*(u16*)(e+4));
  s(" replay_ms=");n(*(u16*)(e+10));s(" delay=");n(*(u16*)(e+12));
  s(" wave=0x");h(*(u16*)(e+16),2);s(" period=");n(*(u16*)(e+18));s(" mag=");n(*(u16*)(e+20));
  u32 len=*(u32*)(e+36);const u8*d=*(const u8**)(e+40);clen=len*2;s(" bytes=");n(clen);s(" raw=");
  for(i=0;i<44;i++)h(e[i],2);
  s(" data=");if(clen<=2048)for(i=0;i<clen;i++)h(d[i],2);end();return 0;}
 begin("ioctl nr=0x");h(nr,2);s(" size=");n(sz);s(" arg=0x");h((u32)a,8);end();
 if(nr==0x84){*(int*)a=16;return 0;}
 if(nr==0x81)return 0;
 if(nr>=0x20&&nr<0x40){u8*b=a;u32 i;for(i=0;i<sz;i++)b[i]=0;if(nr==0x20&&sz>2)b[2]=0x20;if(nr==0x35&&sz>11){b[10]=3;b[11]=0x20;}return sz;}
 return 0;}
long write(int fd,const void*b,unsigned long c){
 if(fd==vfd&&fd>=0){const u8*p=b;u32 o;for(o=0;o+16<=c;o+=16){begin("event type=");n(*(u16*)(p+o+8));s(" code=");n(*(u16*)(p+o+10));s(" value=");n(*(u32*)(p+o+12));end();}return c;}
 return ret(sc(4,fd,(long)b,c,0,0,0));}
int sysinfo_init(void**c){*c=(void*)1;return 0;}
void sysinfo_finish(void*c){}
extern char*__strdup(const char*);
int sysinfo_get_value(void*c,const char*k,u8**d,unsigned long*l){begin("sysinfo ");s(k);end();if(eq(k,"/component/product")){*d=(u8*)__strdup("RM-696");*l=6;return 0;}return -1;}
