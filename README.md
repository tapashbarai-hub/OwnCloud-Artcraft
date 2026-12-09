# CloudUp Personal Cloud (Nextcloud + HTTPS + WordCraft, DeckCraft, GridCraft, PdfCraft)

A self-hosted personal cloud image built on **Nextcloud 35 (Apache + SSL/HTTPS)** with the **ArtCraft** browser-native WebAssembly editors pre-installed and enabled:

- **WordCraft** (`integration_wordcraft`) — `.docx`, `.docm`, `.dotx`, `.doc`, `.odt`, `.rtf`
- **DeckCraft** (`integration_deckcraft`) — `.pptx`, `.potx`, `.ppsx`, `.deckcraft`
- **GridCraft** (`integration_gridcraft`) — `.xlsx`, `.xlsm`, `.xlsb`, `.xls`, `.ods`, `.csv`, `.tsv`
- **PdfCraft** (`integration_pdfcraft`) — `.pdf` reading, annotation, forms, redaction, page organization, signing

Because all four editors run inside your browser via WebAssembly (`application/wasm`) and sync directly over Nextcloud WebDAV, no separate Collabora/OnlyOffice document server is needed. HTTPS also enables WebGPU (alongside WebGL2) from any LAN/server IP.

---

## Quick Start (Docker Compose)

Run on your server inside this directory:

```sh
docker compose up -d --build
```

Wait ~30–60 seconds on the very first launch while MariaDB initializes and Nextcloud runs automatic setup + app enablement. You can watch progress with:

```sh
docker compose logs -f app
```

Once ready, open over **HTTPS** from **any IP or hostname** on port **8085**:

- **URL:** `https://<your-server-ip>:8085` (or `https://localhost:8085`)
- **Login ID:** `Admin`
- **Password:** `Admin#2027`
- If the Cloudflair Tunnel dose not wotk by default with https:// then
1. Set Service Type to HTTPS and URL to 127.0.0.1:8085 (or localhost:8085).
2. Open Additional application settings -> TLS -> turn No TLS Verify ON (noTLSVerify: true).
3. Save the hostname and test the tunnel you created

> **Self-signed certificate note:** On first start, the container automatically generates a 10-year self-signed TLS certificate (persisted in the `ssl_certs` volume). Your browser will show a one-time certificate warning on a private/LAN IP; click **Advanced -> Proceed** to continue.
>
> To use your own certificate (e.g., from `mkcert` or an internal CA), place `cert.pem` and `key.pem` in a host folder and replace `ssl_certs:/etc/apache2/ssl` in `docker-compose.yml` with `./certs:/etc/apache2/ssl:ro`.
>
> **Security note:** Change the `Admin` password and database passwords in `.env` (see `.env.example`) or in Nextcloud **Personal Settings -> Security** after your first login.

---

### Cloudflare Zero Trust Tunnel (`cloudflared`)

If you expose this server through a Cloudflare Tunnel (e.g., `https://your-subdomain.example.com`):

1. Set the tunnel service type to **HTTPS** and URL to **`127.0.0.1:8085`** (or `localhost:8085`).
2. Under **Additional application settings -> TLS**, enable **No TLS Verify** (`noTLSVerify: true`), because the origin uses a self-signed certificate. (Without this, Cloudflare returns **502 Bad Gateway**.)

---

## Standalone Docker Image Build & Run (Optional)

If you want to build and run the custom image directly without Compose (using SQLite):

```sh
docker build -t cloudup-nextcloud:latest .
docker run -d \
  --name cloudup \
  -p 0.0.0.0:8085:443 \
  -e SQLITE_DATABASE=nextcloud \
  -v cloudup_html:/var/www/html \
  -v cloudup_ssl:/etc/apache2/ssl \
  cloudup-nextcloud:latest
```

`NEXTCLOUD_ADMIN_USER=Admin`, `NEXTCLOUD_ADMIN_PASSWORD=Admin#2027`, and `NEXTCLOUD_TRUSTED_DOMAINS=*` are baked into the image as defaults.

---

## File Layout

- [Dockerfile](Dockerfile) — Builds on `nextcloud:35-apache`, enables Apache `mod_ssl` + `.wasm` MIME/deflate config, verifies SHA-256 checksums, installs the 4 Craft apps into `/usr/src/nextcloud/custom_apps`, and sets default admin/trusted-domain env vars.
- [docker-compose.yml](docker-compose.yml) — Deploys Nextcloud (`app` over HTTPS on host port `8085`), `mariadb:11` (`db`), `redis:7-alpine` (`redis`), and background `cron`.
- [apache/cloudup-ssl.conf](apache/cloudup-ssl.conf) — Apache TLS VirtualHost on port `443` (`/etc/apache2/ssl/cert.pem` and `key.pem`).
- [apache/craft-wasm.conf](apache/craft-wasm.conf) — Ensures `.wasm` files are served as `application/wasm` and gzipped.
- [scripts/cloudup-entrypoint.sh](scripts/cloudup-entrypoint.sh) — Auto-generates a persistent self-signed TLS certificate on first startup if none is mounted, then delegates to Nextcloud's `/entrypoint.sh`.
- [hooks/post-installation/10-craft-apps.sh](hooks/post-installation/10-craft-apps.sh) — Enables all 4 apps, sets `open_by_default = true`, and ensures `*` is in `trusted_domains`.
- [hooks/post-upgrade/10-craft-apps.sh](hooks/post-upgrade/10-craft-apps.sh) — Syncs updated plugins when upgrading the image.
- [hooks/before-starting/10-ensure-trusted-domains.sh](hooks/before-starting/10-ensure-trusted-domains.sh) — Keeps `*` in `trusted_domains` and backfills missing plugins on existing volumes.
