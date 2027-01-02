# The map server

The game asks one address for places, map data and the pictures of the map one chooses a place on. Behind it can be a small cache on a
shared machine today and a planet database on a dedicated one later. Moving means changing one address.

```
game ──► https://85.215.128.121/atlas ──► map-server.mjs ──► its cache
  │              (main)                                 └──► Overpass, Nominatim, tiles (public, later your own)
  └────► the public ones directly (fallback)
```

| | Main | Fallback, in this order |
|---|---|---|
| Map data | `85.215.128.121` | `overpass-api.de`, `overpass.private.coffee` |
| Place search, names | `85.215.128.121` | `nominatim.openstreetmap.org` |
| Map pictures | `85.215.128.121` | `tile.openstreetmap.org` |

The game asks `/v1/health` first and waits 5 seconds at most. No answer: the fallback takes over for five minutes, then it tries again. A single refused request goes to the fallback as well.
So the game works before the server does, and while it is down. The fallback is run by volunteers: fine for an outage, not for a release.

The main address is `map_server` in `godot/project.godot`. The fallback stands in `godot/scripts/world/map_maker.gd` (`overpass`, `nominatim`, `pictures`).

## Stage 1: a cache beside what already runs

For `85.215.128.121`, Debian or Ubuntu. A Caddy already answers there on ports 80 and 443, so the map server moves in behind it. Needs Node 20 or newer, some 100 MB of memory and the disk space you give it. No packages, no database.

### 1. Node

```bash
node --version
```

Older than 20, or not there: take it from [nodesource](https://github.com/nodesource/distributions) or your distribution.

### 2. The files

On your own computer, in the repository:

```bash
scp -r server root@85.215.128.121:/tmp/felony-map
```

Then on the server:

```bash
sudo useradd --system --home /opt/felony-map --create-home felonymap
```

```bash
sudo cp -r /tmp/felony-map/map-server.mjs /tmp/felony-map/queries /opt/felony-map/
```

```bash
sudo cp -n /tmp/felony-map/config.example.json /opt/felony-map/config.json
```

```bash
sudo chown -R felonymap: /opt/felony-map
```

### 3. The settings

```bash
sudo nano /opt/felony-map/config.json
```

Put a web or e-mail address into `contact`. It goes into the User-Agent, and the public servers insist on one: without it they may block you. The rest can stay:

| Setting | Means |
|---|---|
| `port`, `host` | `8790` on this machine only. Caddy talks to it, nobody else |
| `cacheDays`, `cacheGB` | How long and how much is kept. Not below 7 days: the tile servers ask for that |
| `mapsPerHour`, `searchesPerHour`, `tilesPerHour` | Per player address |
| `perDay` | Of each public server, for all players together. Used up: the game asks the fallback itself |

### 4. The service

`/etc/systemd/system/felony-map.service`:

```ini
[Unit]
Description=Felony Atlas map server
After=network-online.target
Wants=network-online.target

[Service]
User=felonymap
WorkingDirectory=/opt/felony-map
ExecStart=/usr/bin/env node map-server.mjs config.json
Restart=on-failure
MemoryMax=1G
ProtectSystem=strict
ReadWritePaths=/opt/felony-map
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
```

```bash
sudo systemctl enable --now felony-map
```

```bash
curl http://127.0.0.1:8790/v1/health
```

That has to work before you go on.

### 5. Caddy, with a certificate for the bare address

Let's Encrypt gives out certificates for IP addresses, if one asks for the profile `shortlived` (six days, renewed by Caddy). That needs Caddy 2.10.2 or newer and ports 80 and 443 open to the world:

```bash
caddy version
```

In the `Caddyfile`, beside what is there. If it already has a block for this address, put only the `handle_path` part into it, before the other routes:

```
85.215.128.121 {
	tls {
		issuer acme {
			profile shortlived
		}
	}
	handle_path /atlas/* {
		reverse_proxy 127.0.0.1:8790 {
			transport http {
				response_header_timeout 240s
			}
		}
	}
	handle {
		respond 404
	}
}
```

```bash
sudo caddy validate --config /etc/caddy/Caddyfile
```

```bash
sudo systemctl reload caddy
```

Tried: a current Caddy takes this block, the routes work through it, and the game accepts a certificate for an IP address. **Not tried: whether Let's Encrypt gives out the certificate for this address**, since that only works on the server itself.

If it does not work:

- **Caddy runs in a container.** Then `127.0.0.1` is the container. Use `host.docker.internal:8790`, add `extra_hosts: ["host.docker.internal:host-gateway"]` to the Caddy service, and set `"host": "172.17.0.1"` (the address of `docker0`) in `config.json`. Keep port 8790 closed in the firewall.
- **"no certificate available", or `curl` fails and the game does not.** Programs send no name along when they ask for an address. Add `default_sni 85.215.128.121` to the global options at the top of the `Caddyfile`.
- **The certificate is not issued.** `journalctl -u caddy` says why. Mostly port 80 is closed, or Caddy is too old.
- **A domain is less trouble** in the long run: it survives a move to another machine, and versions of the game that are out there keep working. A subdomain with an A record to `85.215.128.121`, the same block under that name without the `tls` part, and the new address in `project.godot`. Do that before the game is sold.

nginx instead, in a `server` block with a certificate:

```nginx
location /atlas/ {
    proxy_pass http://127.0.0.1:8790/;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_read_timeout 240s;
}
```

### 6. Check it from outside

```bash
curl https://85.215.128.121/atlas/v1/health
```

```bash
curl "https://85.215.128.121/atlas/v1/search?text=Karlsruhe&lang=de"
```

```bash
curl -o tile.png https://85.215.128.121/atlas/v1/tile/13/4287/2813
```

The game needs nothing: the address is in `godot/project.godot` already. NEW GAME > CITY > BUILD A NEW CITY > CHOOSE ON THE MAP, and `tiles` in `/v1/health` counts up. To try another server without a build: MAP SERVER on the same page.

What the game asked and what came back is in `network.log`, in the folder `logs` of the game's user data, and on the console (F7, then `net`): every address, the answer, its size, the time, and the reason when there was none, such as a certificate nobody believes.

### 7. Later

- **Update**: copy `map-server.mjs` and `queries/` again, then `sudo systemctl restart felony-map`. Do it before a version of the game that asks a new question (`MapMaker.QUERY`) comes out. The cache stays valid.
- **Look**: `journalctl -u felony-map -f`, and `/v1/health` for how much of the daily share is used.
- **Empty the cache**: stop the service, delete `/opt/felony-map/cache`, start it.

What stage 1 cannot do: it still asks public servers for every place nobody asked for before. `perDay` limits that. Enough for testers, not for a release.

## Stage 2: a region of your own

An Overpass and a Nominatim database for, say, Baden-Württemberg, on the same machine if it has room. Two images others maintain:
[wiktorn/overpass-api](https://hub.docker.com/r/wiktorn/overpass-api) and [mediagis/nominatim](https://hub.docker.com/r/mediagis/nominatim).
**This stage was not tried here**; variable names change between versions, so read the page of the version you take. The idea:

- Overpass: `OVERPASS_MODE=init`, `OVERPASS_PLANET_URL` with the extract, `OVERPASS_DIFF_URL` with its updates.
- Nominatim: `PBF_URL` with the extract, `REPLICATION_URL` with its updates.
- Publish both ports on `127.0.0.1` only.

Map pictures of your own need a tile server beside it, such as [overv/openstreetmap-tile-server](https://hub.docker.com/r/overv/openstreetmap-tile-server); its address goes first into `tiles`. They are the least urgent part: a few dozen per new city.

Then put them first in `config.json`, with what they know as `area`. Whatever lies outside goes to the next one. `area` is a box (`[47.5, 7.5, 49.8, 10.5]`: south, west,
north, east) or a `.poly` file beside `config.json`. Countries are no boxes: one around Germany, Austria and Switzerland has Strasbourg and Prague in it. Geofabrik has the borders
of each of its extracts, for these three countries:

```bash
sudo curl -o /opt/felony-map/dach.poly https://download.geofabrik.de/europe/dach.poly
```


```json
"overpass": [
  { "url": "http://127.0.0.1:12345/api/interpreter", "area": "dach.poly", "gapMs": 0 },
  { "url": "https://overpass-api.de/api/interpreter", "perDay": 100 }
],
"nominatim": [
  { "url": "https://nominatim.openstreetmap.org/search", "perDay": 1000, "gapMs": 1100 }
]
```

With more countries in the database: fetch the `.poly` file that belongs to the new extract, change `area`, restart the service. The cache stays, except when the server ran without `area` before:
then empty cities may be in it, and it has to go (see Later).

A regional Nominatim does not know that a place is outside its region, it finds nothing or the wrong village. Keep the public one until stage 3, or sell only the region.

## Stage 3: the planet

Both databases for the whole world on a dedicated machine with fast SSDs. Look up the current disk and memory needs before renting; both grow every year. Remove the public servers from
`config.json`, copy the cache, point the subdomain to the new machine. The game notices nothing.

## Routes

| Route | Answer |
|---|---|
| `/v1/map?lat=&lon=&half=&q=5` | Overpass JSON, gzip. `half` in metres, up to 2000. `q`: which file in `queries/` |
| `/v1/search?text=&lang=` | `{ lat, lon, title, country }`, or `{}` |
| `/v1/name?lat=&lon=&lang=` | The same as the search, for a point: the town or quarter around it |
| `/v1/tile/z/x/y` | PNG, 256 x 256, up to zoom 18 |
| `/v1/health` | that it lives |

Positions are rounded to a grid, so neighbours share an answer. Old answers are used when nobody else answers.

## Licence and privacy

- The data is © OpenStreetMap contributors, [ODbL](https://www.openstreetmap.org/copyright). The game says so on the title screen and under CREDITS; the map packages are derived databases, so whoever gets one may have it under the ODbL.
- The server keeps IP addresses in memory to count requests, and writes none to its log. The web server in front of it does log them unless told not to. A place search can be somebody's home address: say in the privacy policy that searches go to this server, and to OpenStreetMap's while stage 1 or 2 lasts or when this server does not answer.
- The [tile policy](https://operations.osmfoundation.org/policies/tiles/) allows pictures for what somebody is looking at, with a cache of 7 days or more, a User-Agent with a contact, and the credit on the map. No fetching in advance. The game and the server keep to that; do not "warm up" the cache with a script.
