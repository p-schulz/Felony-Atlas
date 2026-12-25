# The map server

The game asks one address for places and map data. Behind it can be a small cache on a shared machine today and a planet database on
a dedicated one later. Moving means changing one address.

```
game ──► map-server.mjs ──► its cache
                       └──► Overpass, Nominatim (public, later your own)
```

Without a server the game asks the public ones itself. That is fine for development and not for a released game: they are run by volunteers.

## Stage 1: a cache beside what already runs

Needs Node 20 or newer, some 100 MB of memory and the disk space you give it. No packages, no database.

```bash
sudo useradd --system --home /opt/felony-map --create-home felonymap
```

```bash
sudo cp -r server/map-server.mjs server/queries /opt/felony-map/
```

```bash
sudo cp server/config.example.json /opt/felony-map/config.json
```

```bash
sudo chown -R felonymap: /opt/felony-map
```

In `config.json`: put an address into `contact` (it goes into the User-Agent, public servers want to know whom to write to). The port listens on this machine only.

`/etc/systemd/system/felony-map.service`:

```ini
[Unit]
Description=Felony Atlas map server
After=network-online.target

[Service]
User=felonymap
WorkingDirectory=/opt/felony-map
ExecStart=/usr/bin/node map-server.mjs config.json
Restart=on-failure
MemoryMax=1G
ProtectSystem=strict
ReadWritePaths=/opt/felony-map
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl enable --now felony-map
```

Then a path or a subdomain in the web server that is there already. A subdomain moves more easily later. nginx, in a `server` block with a certificate:

```nginx
location /atlas/ {
    proxy_pass http://127.0.0.1:8790/;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_read_timeout 240s;
}
```

Caddy:

```
handle_path /atlas/* {
    reverse_proxy 127.0.0.1:8790
}
```

Check it:

```bash
curl https://maps.example.org/atlas/v1/health
```

Put the address into the game, `godot/project.godot`:

```ini
[felony]
map_server="https://maps.example.org/atlas"
```

To try it without a build: NEW CITY > MAP SERVER in the menu.

What stage 1 cannot do: it still asks public servers for every place nobody asked for before. `perDay` limits that. Enough for testers, not for a release.

## Stage 2: a region of your own

An Overpass and a Nominatim database for, say, Baden-Württemberg, on the same machine if it has room. Two images others maintain:
[wiktorn/overpass-api](https://hub.docker.com/r/wiktorn/overpass-api) and [mediagis/nominatim](https://hub.docker.com/r/mediagis/nominatim).
**This stage was not tried here**; variable names change between versions, so read the page of the version you take. The idea:

- Overpass: `OVERPASS_MODE=init`, `OVERPASS_PLANET_URL` with the extract, `OVERPASS_DIFF_URL` with its updates.
- Nominatim: `PBF_URL` with the extract, `REPLICATION_URL` with its updates.
- Publish both ports on `127.0.0.1` only.

Then put them first in `config.json`, with the box they know (south, west, north, east). Whatever lies outside goes to the next one:

```json
"overpass": [
  { "url": "http://127.0.0.1:12345/api/interpreter", "area": [47.5, 7.5, 49.8, 10.5], "gapMs": 0 },
  { "url": "https://overpass-api.de/api/interpreter", "perDay": 100 }
],
"nominatim": [
  { "url": "https://nominatim.openstreetmap.org/search", "perDay": 1000, "gapMs": 1100 }
]
```

A regional Nominatim does not know that a place is outside its region, it finds nothing or the wrong village. Keep the public one until stage 3, or sell only the region.

## Stage 3: the planet

Both databases for the whole world on a dedicated machine with fast SSDs. Look up the current disk and memory needs before renting; both grow every year. Remove the public servers from
`config.json`, copy the cache, point the subdomain to the new machine. The game notices nothing.

## Routes

| Route | Answer |
|---|---|
| `/v1/map?lat=&lon=&half=&q=1` | Overpass JSON, gzip. `half` in metres, up to 2000. `q`: which file in `queries/` |
| `/v1/search?text=&lang=` | `{ lat, lon, title, country }`, or `{}` |
| `/v1/health` | that it lives |

Positions are rounded to a grid, so neighbours share an answer. Old answers are used when nobody else answers.

## Licence and privacy

- The data is © OpenStreetMap contributors, [ODbL](https://www.openstreetmap.org/copyright). The game says so on the title screen and under CREDITS; the map packages are derived databases, so whoever gets one may have it under the ODbL.
- The server keeps IP addresses in memory to count requests, and writes none to its log. The web server in front of it does log them unless told not to. A place search can be somebody's home address: say in the privacy policy that searches go to this server, and to OpenStreetMap's while stage 1 or 2 lasts.
