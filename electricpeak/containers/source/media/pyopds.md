# PyOPDS

PyOPDS scans `/mnt/data/torrents/books` recursively for EPUBs every five
minutes. This is the host path corresponding to the old LazyLibrarian qBittorrent
download path `/data/books`; check the active qBittorrent category settings if
downloads are saved elsewhere. Books are mounted read-only, while metadata and
reading state are stored in `/var/lib/electricpeak/appdata/pyopds`.

The OPDS catalog is at `http://127.0.0.1:8090/opds` on Electricpeak. It can be
accessed through an SSH tunnel, or a private Envoy route can point to
`pyopds:8080` on the `electricpeak` Docker network. No Envoy route is configured
here. The catalog is public by default to clients that can reach it; configure
authentication and HTTPS before exposing it beyond trusted clients.
