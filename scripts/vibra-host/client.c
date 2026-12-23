extern int printf(const char*,...);extern int open(const char*,int,...);extern long read(int,void*,unsigned long);extern int close(int);extern int atoi(const char*);extern int usleep(unsigned);
extern int ImmVibeInitialize(int);extern int ImmVibeOpenDevice(int,int*);extern int ImmVibeGetIVTEffectCount(const void*);
extern int ImmVibeGetIVTEffectName(const void*,int,int,char*);extern int ImmVibeGetIVTEffectType(const void*,int,int*);extern int ImmVibeGetIVTEffectDuration(const void*,int,int*);
extern int ImmVibePlayIVTEffect(int,const void*,int,int*);extern int ImmVibeStopAllPlayingEffects(int);extern int ImmVibeCloseDevice(int);extern int ImmVibeTerminate(void);
extern int ImmVibePlayPeriodicEffect(int,int,int,int,int,int,int,int,int,int*);
static char b[262144];
int main(int c,char**v){int h=-1,e=-1,i,r,t,d;char nm[256];
 if(c<4)return 2;
 r=ImmVibeInitialize(atoi(v[1]));printf("init %d\n",r);if(r<0)return 1;
 r=ImmVibeOpenDevice(0,&h);printf("open %d\n",r);if(r<0)return 1;
 if(v[2][0]=='/'){int f=open(v[2],0);printf("ivt %ld\n",read(f,b,sizeof b));close(f);
  r=ImmVibeGetIVTEffectCount(b);
  if(v[3][0]=='l'){for(i=0;i<r;i++){nm[0]=0;t=d=-1;ImmVibeGetIVTEffectName(b,i,256,nm);ImmVibeGetIVTEffectType(b,i,&t);ImmVibeGetIVTEffectDuration(b,i,&d);printf("%d type %d ms %d %s\n",i,t,d,nm);}}
  else{r=ImmVibePlayIVTEffect(h,b,atoi(v[3]),&e);printf("play %d\n",r);}
 }else{r=ImmVibePlayPeriodicEffect(h,atoi(v[2]),atoi(v[3]),atoi(v[4]),0,0,0,0,0,&e);printf("play %d\n",r);}
 usleep(c>5?atoi(v[5]):1500000);
 ImmVibeStopAllPlayingEffects(h);usleep(200000);ImmVibeCloseDevice(h);ImmVibeTerminate();return 0;}
__asm__(".global _start\n.arm\n_start:\nmov fp,#0\nmov lr,#0\npop {r1}\nmov r2,sp\npush {r2}\npush {r0}\nldr ip,=0\npush {ip}\nldr r0,=main\nldr r3,=0\nbl __libc_start_main\nbl abort\n");
