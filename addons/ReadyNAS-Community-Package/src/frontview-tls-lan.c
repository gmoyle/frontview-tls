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
#include <net/if.h>
#include <sys/ioctl.h>
#include <netinet/in.h>
#include <poll.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/types.h>
#include <sys/wait.h>
static void relay(mbedtls_ssl_context *tls) {
  int up = socket(AF_INET, SOCK_STREAM, 0);
  struct sockaddr_in addr = {.sin_family = AF_INET,
                             .sin_port = htons(18079),
                             .sin_addr.s_addr = htonl(INADDR_LOOPBACK)};
  if (up < 0 || connect(up, (struct sockaddr *)&addr, sizeof addr))
    return;
  struct pollfd fds[2] = {{0, POLLIN, 0}, {up, POLLIN, 0}};
  unsigned char buf[8192];
  for (;;) {
    int buffered = mbedtls_ssl_check_pending(tls);
    int r = poll(fds, 2, buffered ? 0 : 65000);
    if (r < 0 && errno == EINTR)
      continue;
    if (r < 0 || (!r && !buffered))
      break;
    if (fds[1].revents) {
      int n = read(up, buf, sizeof buf);
      if (n <= 0)
        break;
      for (int pos = 0; pos < n;) {
        int m = mbedtls_ssl_write(tls, buf + pos, n - pos);
        if (m <= 0)
          goto done;
        pos += m;
      }
    }
    if (buffered || fds[0].revents) {
      int n = mbedtls_ssl_read(tls, buf, sizeof buf);
      if (n == MBEDTLS_ERR_SSL_WANT_READ)
        continue;
      if (n <= 0)
        break;
      for (int pos = 0; pos < n;) {
        int m = write(up, buf + pos, n - pos);
        if (m <= 0)
          goto done;
        pos += m;
      }
    }
  }
done:
  close(up);
  mbedtls_ssl_close_notify(tls);
}

static int handle(void) {
  alarm(25);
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
  alarm(300);
  relay(&ssl);
  return 0;
}
/* True when the caller is on the same local network as the address it reached.
   Looked up for every connection, so a new address from DHCP needs no setup. */
static int same_network(int client, struct in_addr peer) {
  struct sockaddr_in here;
  socklen_t len = sizeof here;
  struct ifreq list[16];
  struct ifconf conf = {.ifc_len = sizeof list, .ifc_req = list};
  if (getsockname(client, (struct sockaddr *)&here, &len) ||
      ioctl(client, SIOCGIFCONF, &conf))
    return 0;
  for (int i = 0; i < conf.ifc_len / (int)sizeof *list; i++) {
    struct in_addr mine = ((struct sockaddr_in *)&list[i].ifr_addr)->sin_addr;
    if (mine.s_addr != here.sin_addr.s_addr ||
        ioctl(client, SIOCGIFNETMASK, &list[i]))
      continue;
    in_addr_t mask =
        ((struct sockaddr_in *)&list[i].ifr_netmask)->sin_addr.s_addr;
    return mask && (peer.s_addr & mask) == (mine.s_addr & mask);
  }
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
  int port = argc == 2 ? atoi(argv[1]) : 0;
  if (port < 1024 || port > 65535)
    return 2;
  struct sockaddr_in addr = {.sin_family = AF_INET, .sin_port = htons(port),
                             .sin_addr.s_addr = htonl(INADDR_ANY)};
  if (geteuid() != 65532 || getegid() != 65532)
    return 4;
  signal(SIGPIPE, SIG_IGN);
  int fd = socket(AF_INET, SOCK_STREAM, 0), one = 1;
  if (fd < 0 || setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one) ||
      bind(fd, (struct sockaddr *)&addr, sizeof addr) || listen(fd, 12)) {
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
    if (count >= 12 || !same_network(client, peer.sin_addr)) {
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
