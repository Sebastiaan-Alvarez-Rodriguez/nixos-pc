#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>

static int (*real_bind)(int, const struct sockaddr *, socklen_t) = NULL;
static int (*real_getifaddrs)(struct ifaddrs **) = NULL;

int bind(int sockfd, const struct sockaddr *addr, socklen_t addrlen) {
    if (!real_bind)
        real_bind = dlsym(RTLD_NEXT, "bind");

    if (addr && addr->sa_family == AF_INET && addrlen >= sizeof(struct sockaddr_in)) {
        const struct sockaddr_in *in_addr = (const struct sockaddr_in *)addr;

        if (ntohs(in_addr->sin_port) == 0) {
            const char *port_env = getenv("BIND_PORT_OVERRIDE_PORT");
            const char *iface_ip = getenv("BIND_PORT_OVERRIDE_INTERFACE");

            if (port_env && *port_env) {
                int base_port = atoi(port_env);
                struct sockaddr_in mod_addr;
                memcpy(&mod_addr, in_addr, sizeof(struct sockaddr_in));

                // Only rewrite 0.0.0.0 if a specific non-0.0.0.0 IP was requested
                if (iface_ip && *iface_ip && strcmp(iface_ip, "0.0.0.0") != 0 && mod_addr.sin_addr.s_addr == htonl(INADDR_ANY))
                    inet_pton(AF_INET, iface_ip, &mod_addr.sin_addr);

                for (int offset = 0; offset < 100; offset++) {
                    int try_port = base_port + offset;
                    if (try_port > 65535) break;

                    mod_addr.sin_port = htons((uint16_t)try_port);
                    int res = real_bind(sockfd, (struct sockaddr *)&mod_addr, addrlen);
                    if (res == 0 || errno != EADDRINUSE)
                        return res;
                }
            }
        }
    }

    return real_bind(sockfd, addr, addrlen);
}

int getifaddrs(struct ifaddrs **ifap) {
    if (!real_getifaddrs)
        real_getifaddrs = dlsym(RTLD_NEXT, "getifaddrs");

    int res = real_getifaddrs(ifap);
    if (res != 0 || !ifap || !*ifap)
        return res;

    const char *allow_iface = getenv("BIND_ALLOW_IFACE");
    if (!allow_iface || !*allow_iface)
        return res;

    struct ifaddrs *curr = *ifap;
    struct ifaddrs *prev = NULL;

    while (curr) {
        struct ifaddrs *next = curr->ifa_next;
        int keep = 1;
        // Keep loopback (lo) and the explicitly allowed interface name (e.g. enp2s0)
        if (curr->ifa_name && !(curr->ifa_flags & IFF_LOOPBACK) && strcmp(curr->ifa_name, allow_iface) != 0)
            keep = 0;
        if (!keep) {
            if (prev)
                prev->ifa_next = next;
            else
                *ifap = next;
        } else {
            prev = curr;
        }
        curr = next;
    }
    return res;
}
