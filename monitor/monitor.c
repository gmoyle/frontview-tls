#define _GNU_SOURCE
#define _FILE_OFFSET_BITS 64
#include <errno.h>
#include <mbedtls/ctr_drbg.h>
#include <mbedtls/entropy.h>
#include <mbedtls/error.h>
#include <mbedtls/ssl.h>
#include <psa/crypto.h>
#include <signal.h>
#include <stdio.h>
#include <unistd.h>
static int tx(void *p, const unsigned char *b, size_t n) {
  ssize_t r;
  do
    r = write(1, b, n);
  while (r < 0 && errno == EINTR);
  return r < 0 ? MBEDTLS_ERR_SSL_INTERNAL_ERROR : r;
}
static int rx(void *p, unsigned char *b, size_t n) {
  ssize_t r;
  do
    r = read(0, b, n);
  while (r < 0 && errno == EINTR);
  return r < 0 ? MBEDTLS_ERR_SSL_INTERNAL_ERROR : r;
}
#define OK(x)                                                                  \
  do {                                                                         \
    int rc = (x);                                                              \
    if (rc) {                                                                  \
      char err[256];                                                           \
      mbedtls_strerror(rc, err, sizeof err);                                   \
      fprintf(stderr, "%d %d %s\n", __LINE__, rc, err);                        \
      return 1;                                                                \
    }                                                                          \
  } while (0)
#include <arpa/inet.h>
#include <fcntl.h>
#include <grp.h>
#include <netinet/in.h>
#include <poll.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
typedef unsigned long long U;
static void metric(FILE *o, const char *name, U val) {
  fprintf(o, ",\"%s\":%llu", name, val);
}
static void sample(FILE *o) {
  FILE *f;
  char line[512], key[64];
  U a, b, c, d, e, g, h, i;
  fprintf(o, "{\"schema\":1");
  f = fopen("/proc/uptime", "r");
  if (f) {
    if (fscanf(f, "%llu", &a) == 1)
      metric(o, "uptime", a);
    fclose(f);
  }
  f = fopen("/proc/stat", "r");
  if (f) {
    if (fscanf(f, "cpu %llu %llu %llu %llu %llu %llu %llu %llu", &a, &b, &c, &d,
               &e, &g, &h, &i) == 8) {
      metric(o, "busy", a + b + c + g + h + i);
      metric(o, "total", a + b + c + d + e + g + h + i);
      metric(o, "wait", e);
    }
    fclose(f);
  }
  f = fopen("/proc/loadavg", "r");
  if (f) {
    if (fscanf(f, "%llu.%llu", &a, &b) == 2)
      metric(o, "load100", a * 100 + b);
    fclose(f);
  }
  f = fopen("/proc/meminfo", "r");
  if (f) {
    while (fgets(line, sizeof line, f)) {
      if (sscanf(line, "%63[^:]: %llu", key, &a) == 2 &&
          (!strcmp(key, "MemTotal") || !strcmp(key, "MemFree") ||
           !strcmp(key, "Buffers") || !strcmp(key, "Cached") ||
           !strcmp(key, "SwapTotal") || !strcmp(key, "SwapFree")))
        metric(o, key, a);
    }
    fclose(f);
  }
  f = fopen("/proc/net/dev", "r");
  if (f) {
    while (fgets(line, sizeof line, f))
      if (sscanf(line, " eth0: %llu %*s %*s %*s %*s %*s %*s %*s %llu", &a,
                 &b) == 2) {
        metric(o, "rx", a);
        metric(o, "tx", b);
      }
    fclose(f);
  }
  f = fopen("/ramfs/readynas-monitor/health", "r");
  if (f) {
    while (fgets(line, sizeof line, f)) {
      if (sscanf(line, "%63[a-z0-9_] %llu", key, &a) != 2)
        continue;
      if (!strcmp(key, "health_time")) {
        metric(o, "health_time", a);
      } else if (!strcmp(key, "capacity") || !strcmp(key, "used") ||
                 !strcmp(key, "available") || !strcmp(key, "inodes") ||
                 !strcmp(key, "temperature") || !strcmp(key, "volume_ok") ||
                 !strcmp(key, "fan") || !strcmp(key, "redundant") ||
                 !strncmp(key, "disk", 4))
        metric(o, key, a);
    }
    fclose(f);
  }
  f = fopen("/ramfs/readynas-monitor/inventory", "r");
  if (f) {
    if (fscanf(f, "%llu %llu %llu %llu", &a, &b, &c, &d) == 4) {
      metric(o, "music_files", a);
      metric(o, "music_bytes", b);
      metric(o, "music_date", c);
      metric(o, "music_errors", d);
    }
    fclose(f);
  }
  fprintf(o, "}\n");
}
static void respond(mbedtls_ssl_context *tls) {
  char req[4096] = {0}, body[4096], res[4608];
  int n = 0;
  while (!strstr(req, "\r\n\r\n")) {
    int got =
        mbedtls_ssl_read(tls, (unsigned char *)req + n, sizeof(req) - 1 - n);
    if (got <= 0)
      return;
    n += got;
    if (n >= 4095)
      return;
  }
  if (strncmp(req, "GET /metrics HTTP/1.1\r\n", 23) &&
      strncmp(req, "GET /metrics HTTP/1.0\r\n", 23))
    return;
  FILE *o = fmemopen(body, sizeof body, "w");
  if (!o)
    return;
  sample(o);
  if (fclose(o))
    return;
  n = snprintf(
      res, sizeof res,
      "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nCache-Control: "
      "no-store\r\nContent-Length: %u\r\nConnection: close\r\n\r\n%s",
      (unsigned)strlen(body), body);
  if (n <= 0 || n >= (int)sizeof res)
    return;
  for (int pos = 0; pos < n;) {
    int m = mbedtls_ssl_write(tls, (unsigned char *)res + pos, n - pos);
    if (m <= 0)
      return;
    pos += m;
  }
  mbedtls_ssl_close_notify(tls);
}

static int handle(void) {
  alarm(10);
  mbedtls_ssl_context ssl;
  mbedtls_ssl_config cfg;
  mbedtls_pk_context pk;
  mbedtls_x509_crt cert;
  mbedtls_entropy_context entropy;
  mbedtls_ctr_drbg_context rng;
  mbedtls_ssl_init(&ssl);
  mbedtls_ssl_config_init(&cfg);
  mbedtls_pk_init(&pk);
  mbedtls_x509_crt_init(&cert);
  mbedtls_entropy_init(&entropy);
  mbedtls_ctr_drbg_init(&rng);
  OK(psa_crypto_init());
  OK(mbedtls_ctr_drbg_seed(&rng, mbedtls_entropy_func, &entropy,
                           (unsigned char *)"frontview-tls", 13));
  OK(mbedtls_x509_crt_parse_file(&cert, "cert.pem"));
  OK(mbedtls_pk_parse_keyfile(&pk, "key.pem", NULL, mbedtls_ctr_drbg_random,
                              &rng));
  OK(mbedtls_ssl_config_defaults(&cfg, MBEDTLS_SSL_IS_SERVER,
                                 MBEDTLS_SSL_TRANSPORT_STREAM,
                                 MBEDTLS_SSL_PRESET_DEFAULT));
  mbedtls_ssl_conf_min_tls_version(&cfg, MBEDTLS_SSL_VERSION_TLS1_2);
  mbedtls_ssl_conf_rng(&cfg, mbedtls_ctr_drbg_random, &rng);
  OK(mbedtls_ssl_conf_own_cert(&cfg, &cert, &pk));
  OK(mbedtls_ssl_setup(&ssl, &cfg));
  mbedtls_ssl_set_bio(&ssl, NULL, tx, rx, NULL);
  OK(mbedtls_ssl_handshake(&ssl));
  alarm(10);
  respond(&ssl);
  return 0;
}
static volatile sig_atomic_t count;
static void reap(int sig) {
  (void)sig;
  int saved = errno;
  while (waitpid(-1, NULL, WNOHANG) > 0)
    count--;
  errno = saved;
}

int main(int argc, char **argv) {
  if (argc == 2 && !strcmp(argv[1], "--sample")) {
    sample(stdout);
    return 0;
  }
  if (argc != 3)
    return 2;
  struct in_addr allowed;
  struct sockaddr_in addr = {.sin_family = AF_INET, .sin_port = htons(8444)};
  if (inet_pton(AF_INET, argv[1], &addr.sin_addr) != 1 ||
      inet_pton(AF_INET, argv[2], &allowed) != 1)
    return 2;
  if (geteuid() != 65531 || getegid() != 65531)
    return 4;
  signal(SIGPIPE, SIG_IGN);
  int fd = socket(AF_INET, SOCK_STREAM, 0), one = 1;
  if (fd < 0 || setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one) ||
      bind(fd, (struct sockaddr *)&addr, sizeof addr) || listen(fd, 2)) {
    perror("listen");
    return 3;
  }
  printf("ready %d\n", getpid());
  fflush(stdout);
  struct sigaction sa = {0};
  sa.sa_handler = reap;
  sa.sa_flags = SA_RESTART | SA_NOCLDSTOP;
  sigemptyset(&sa.sa_mask);
  sigset_t block, old;
  sigemptyset(&block);
  sigaddset(&block, SIGCHLD);
  if (sigaction(SIGCHLD, &sa, NULL) < 0)
    return 6;
  for (;;) {
    struct sockaddr_in peer;
    socklen_t len = sizeof peer;
    int client = accept(fd, (struct sockaddr *)&peer, &len);
    if (client < 0) {
      if (errno == EINTR)
        continue;
      return 5;
    }
    if (peer.sin_addr.s_addr != allowed.s_addr || count >= 2) {
      close(client);
      continue;
    }
    if (sigprocmask(SIG_BLOCK, &block, &old) < 0)
      return 7;
    pid_t pid = fork();
    if (pid == 0) {
      close(fd);
      if (dup2(client, 0) < 0 || dup2(client, 1) < 0)
        _exit(1);
      close(client);
      _exit(handle());
    }
    if (pid > 0)
      count++;
    if (sigprocmask(SIG_SETMASK, &old, NULL) < 0)
      return 8;
    close(client);
  }
}
