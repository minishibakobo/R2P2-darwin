#include <sys/socket.h>

int picorb_darwin_connect(int fd, const struct sockaddr *addr, socklen_t len);
int picorb_darwin_listen(int fd, int backlog);
#define connect(fd, addr, len) picorb_darwin_connect(fd, addr, len)
#define listen(fd, backlog) picorb_darwin_listen(fd, backlog)
