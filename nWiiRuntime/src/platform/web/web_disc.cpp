// Browser: expose the disc image as /game/disc.iso, read lazily over HTTP
// ranges by the WasmFS fetch backend (chunks of 1 MiB, only what the game
// asks for). The URL comes from ?disc= (default "disc.iso"), resolved against
// the page because the backend does not resolve relative URLs.
#ifdef __EMSCRIPTEN__
#include <emscripten.h>
#include <emscripten/wasmfs.h>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <sys/stat.h>
#include <unistd.h>

EM_JS(char *, nwii_disc_url, (), {
  const q = new URLSearchParams(location.search).get('disc') || 'disc.iso';
  return stringToNewUTF8(new URL(q, location.href).href);
});

void nwii_web_mount_disc(const char *game_dir) {
  char *url = nwii_disc_url();
  std::string path = std::string(game_dir) + "/disc.iso";
  backend_t be = wasmfs_create_fetch_backend(url, 1u << 20);
  int fd = wasmfs_create_file(path.c_str(), 0444, be);
  std::printf("[Web] disc %s -> %s (%s)\n", url, path.c_str(),
              fd >= 0 ? "ok" : "FAILED");
  if (fd >= 0)
    close(fd);
  free(url);
}
#endif
