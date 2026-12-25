#include <sys/socket.h>
#include "mruby.h"
#undef connect
#undef listen

static int
nosigpipe(int fd)
{
  if (0 <= fd) {
    int on = 1;
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, sizeof(on));
  }
  return fd;
}

int
picorb_darwin_connect(int fd, const struct sockaddr *addr, socklen_t len)
{
  return connect(nosigpipe(fd), addr, len);
}

int
picorb_darwin_listen(int fd, int backlog)
{
  return listen(nosigpipe(fd), backlog);
}

void
mrb_hal_socket_darwin_gem_init(mrb_state *mrb)
{
}

void
mrb_hal_socket_darwin_gem_final(mrb_state *mrb)
{
}
