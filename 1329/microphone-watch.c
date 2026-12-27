// Says every 0.05 s whether any process on the Mac has an input stream open, and stops the simulator's app if so.
#include <CoreAudio/CoreAudio.h>
#include <stdio.h>
#include <unistd.h>
#include <time.h>
#include <signal.h>
static UInt32 u(AudioObjectID o,AudioObjectPropertySelector s){AudioObjectPropertyAddress a={s,kAudioObjectPropertyScopeGlobal,0};UInt32 v=0,z=4;AudioObjectGetPropertyData(o,&a,0,0,&z,&v);return v;}
int main(void){setvbuf(stdout,0,_IOLBF,0);int last=-1,n=0;for(;;n++){
 AudioObjectID mic=u(kAudioObjectSystemObject,kAudioHardwarePropertyDefaultInputDevice);int run=u(mic,kAudioDevicePropertyDeviceIsRunningSomewhere);
 AudioObjectPropertyAddress a={kAudioHardwarePropertyProcessObjectList,kAudioObjectPropertyScopeGlobal,0};AudioObjectID l[512];UInt32 z=sizeof l;AudioObjectGetPropertyData(kAudioObjectSystemObject,&a,0,0,&z,l);
 int in=0;pid_t p=0;for(UInt32 i=0;i<z/4;i++)if(u(l[i],kAudioProcessPropertyIsRunningInput)){in++;p=u(l[i],kAudioProcessPropertyPID);}
 if(run){FILE*f=fopen("app.pid","r");int k=0;if(f){if(fscanf(f,"%d",&k)==1&&k>1){kill(k,9);printf("KILLED app %d: the Mac's input device is running\n",k);}fclose(f);}}
 int st=run*1000+in;if(st!=last||n%1200==0){time_t t=time(0);char b[32];strftime(b,32,"%T",localtime(&t));printf("%s defaultMicRunning=%d processesWithInput=%d lastPid=%d\n",b,run,in,p);last=st;}usleep(50000);}}
