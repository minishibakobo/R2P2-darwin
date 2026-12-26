#include <errno.h>
#include <stdbool.h>
#include "mruby.h"

bool io_raw_q(void)            { return false; }
void io_raw_bang(bool nonblock) { (void)nonblock; }
void io_cooked_bang(void)      { }
void io_echo_eq(bool flag)     { (void)flag; }
bool io_echo_q(void)           { return true; }
void io__restore_termios(void) { }

int
io_winsize_get(int fd, int *rows, int *cols)
{
  return ENOTTY;
}

int
io_winsize_set(int fd, int rows, int cols)
{
  return ENOTTY;
}

void
mrb_hal_console_darwin_gem_init(mrb_state *mrb)
{
}

void
mrb_hal_console_darwin_gem_final(mrb_state *mrb)
{
}
