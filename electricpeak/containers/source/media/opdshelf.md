# OPDShelf

OPDShelf watches `/mnt/data/torrents/books` recursively for EPUBs and rescans
every five minutes. The torrent directory is mounted read-only so seeding can
continue. Custom covers, thumbnails and metadata live separately under
`/var/lib/electricpeak/appdata/opdshelf`.

The private proxy sends browsers at `/` to the bookshelf and maps `/opds` to
the catalog. OPDS clients can also follow the catalog's own root links.
CrossPoint Sync uses the native catalog at `http://opdshelf:3000/`.

For local checks on Electricpeak, open `http://127.0.0.1:8090/admin` for the
portal or `http://127.0.0.1:8090/` for the feed. Keep these unauthenticated
endpoints on trusted networks.

Replacing PyOPDS leaves its appdata intact. OPDShelf rebuilds its index from
the EPUBs and does not import PyOPDS reading history.
