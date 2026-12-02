#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/un.h>
#include <unistd.h>

static int connect_niri(void) {
  const char *sock_path = getenv("NIRI_SOCKET");
  if (!sock_path || !*sock_path) {
    return -1;
  }

  struct sockaddr_un addr;
  if (strlen(sock_path) >= sizeof(addr.sun_path)) {
    return -1;
  }

  int fd = socket(AF_UNIX, SOCK_STREAM, 0);
  if (fd < 0) {
    return -1;
  }

  struct timeval tv = { .tv_sec = 0, .tv_usec = 200000 };
  setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
  setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

  memset(&addr, 0, sizeof(addr));
  addr.sun_family = AF_UNIX;
  strncpy(addr.sun_path, sock_path, sizeof(addr.sun_path) - 1);

  if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
    close(fd);
    return -1;
  }

  return fd;
}

static int send_all(int fd, const char *buf, size_t len) {
  size_t sent = 0;
  while (sent < len) {
    ssize_t n = write(fd, buf + sent, len - sent);
    if (n <= 0) {
      return -1;
    }
    sent += (size_t)n;
  }
  return 0;
}

static ssize_t read_line(int fd, char *buf, size_t cap) {
  size_t total = 0;
  while (total + 1 < cap) {
    ssize_t n = read(fd, buf + total, cap - 1 - total);
    if (n <= 0) {
      break;
    }
    total += (size_t)n;
    if (memchr(buf + total - n, '\n', (size_t)n) != NULL) {
      break;
    }
  }
  buf[total] = '\0';
  return (ssize_t)total;
}

const char *Xkb_Switch_getXkbLayout(const char *unused) {
  (void)unused;
  static char result[16];
  result[0] = '\0';

  int fd = connect_niri();
  if (fd < 0) {
    return result;
  }

  const char *req = "\"KeyboardLayouts\"\n";
  if (send_all(fd, req, strlen(req)) < 0) {
    close(fd);
    return result;
  }

  char resp[4096];
  ssize_t n = read_line(fd, resp, sizeof(resp));
  close(fd);
  if (n <= 0) {
    return result;
  }

  const char *key = "\"current_idx\":";
  const char *pos = strstr(resp, key);
  if (!pos) {
    return result;
  }

  pos += strlen(key);
  char *end = NULL;
  long idx = strtol(pos, &end, 10);
  if (end == pos || idx < 0) {
    return result;
  }

  snprintf(result, sizeof(result), "%ld", idx);
  return result;
}

const char *Xkb_Switch_setXkbLayout(const char *layout) {
  if (!layout || !*layout) {
    return "";
  }

  char *end = NULL;
  long idx = strtol(layout, &end, 10);
  if (end == layout || idx < 0) {
    return "";
  }

  int fd = connect_niri();
  if (fd < 0) {
    return "";
  }

  char req[128];
  int len = snprintf(
    req,
    sizeof(req),
    "{\"Action\":{\"SwitchLayout\":{\"layout\":{\"Index\":%ld}}}}\n",
    idx
  );
  if (len <= 0 || (size_t)len >= sizeof(req)) {
    close(fd);
    return "";
  }

  if (send_all(fd, req, (size_t)len) == 0) {
    char resp[512];
    read_line(fd, resp, sizeof(resp));
  }

  close(fd);
  return "";
}
