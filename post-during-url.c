// Runs inside the simulator (simctl spawn). Watches dictus_debug.log from a byte offset and
// posts the keyboard's start notification as soon as DictusApp logs the tap's URL: it queues behind the URL handling, so it runs right after the park.
#include <notify.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
int main(int argc, char **argv) {
    static char buf[1 << 20];
    for (int i = 0; i < 15000; i++) {
        FILE *f = fopen(argv[1], "r");
        if (f) {
            fseek(f, atol(argv[2]), SEEK_SET);
            size_t n = fread(buf, 1, sizeof buf - 1, f);
            buf[n] = 0;
            fclose(f);
            if (strstr(buf, "coldStartURLReceived")) {
                notify_post("com.pivi.dictus.startRecording");
                puts("posted");
                return 0;
            }
        }
        usleep(2000);
    }
    puts("no URL");
    return 1;
}
