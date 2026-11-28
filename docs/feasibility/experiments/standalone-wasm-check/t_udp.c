#include <sys/socket.h>
#include <netinet/in.h>
#include <string.h>
#include <stdio.h>
#include <dlfcn.h>
int main(void) {
    int s = socket(AF_INET, SOCK_DGRAM, 0);
    struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_port = htons(27015);
    bind(s, (struct sockaddr *)&a, sizeof a);
    char buf[64]; recvfrom(s, buf, sizeof buf, 0, 0, 0);
    void *h = dlopen("x.so", 0); (void)h;
    puts("done");
    return 0;
}
