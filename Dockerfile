# syntax=docker/dockerfile:1
FROM nextcloud:35-apache

LABEL org.opencontainers.image.title="CloudUp Personal Cloud" \
      org.opencontainers.image.description="Nextcloud 35 with HTTPS/SSL and pre-installed WordCraft, DeckCraft, GridCraft, and PdfCraft WebAssembly editors"

# Default credentials, wildcard trusted domain for any-IP LAN/server access, and higher upload limit
ENV NEXTCLOUD_ADMIN_USER="Admin" \
    NEXTCLOUD_ADMIN_PASSWORD="Admin#2027" \
    NEXTCLOUD_TRUSTED_DOMAINS="*" \
    PHP_MEMORY_LIMIT="512M" \
    PHP_UPLOAD_LIMIT="1024M"

# Enable Apache SSL virtual host and serve .wasm with application/wasm + gzip compression
COPY apache/craft-wasm.conf /etc/apache2/conf-available/craft-wasm.conf
COPY apache/cloudup-ssl.conf /etc/apache2/sites-available/cloudup-ssl.conf
RUN set -eux; \
    mkdir -p /etc/apache2/ssl; \
    sed -i 's/\r$//' /etc/apache2/conf-available/craft-wasm.conf /etc/apache2/sites-available/cloudup-ssl.conf; \
    a2enconf craft-wasm; \
    a2enmod ssl socache_shmcb; \
    a2ensite cloudup-ssl

# Download & SHA-256 verify WordCraft, DeckCraft, GridCraft, and PdfCraft via BuildKit ADD
# (pinned to CyberFox-81/nextcloud_plugins commit f68222070db0521a6ac03f6cf07c7f6e7bd77429)
ADD --checksum=sha256:5ade6fc7869cefd90f2e847ede0f55e05ca13584b5d39eadac34b7f0e6100926 \
    https://github.com/CyberFox-81/nextcloud_plugins/raw/f68222070db0521a6ac03f6cf07c7f6e7bd77429/integration_wordcraft/integration_wordcraft.tar.gz \
    /tmp/craft-plugins/integration_wordcraft.tar.gz
ADD --checksum=sha256:200a9def480136549f6c932e7237d10f72142c3609f188a1c79efcc32e186383 \
    https://github.com/CyberFox-81/nextcloud_plugins/raw/f68222070db0521a6ac03f6cf07c7f6e7bd77429/integration_deckcraft/integration_deckcraft.tar.gz \
    /tmp/craft-plugins/integration_deckcraft.tar.gz
ADD --checksum=sha256:86e6f1851df01341b09922a780c61af8a3bce9a0a751e89719335763d67392c4 \
    https://github.com/CyberFox-81/nextcloud_plugins/raw/f68222070db0521a6ac03f6cf07c7f6e7bd77429/integration_gridcraft/integration_gridcraft.tar.gz \
    /tmp/craft-plugins/integration_gridcraft.tar.gz
ADD --checksum=sha256:b86808e87eeb654715196916b6a52a645951cb6a1c7dc65c5420dfb9386541bb \
    https://github.com/CyberFox-81/nextcloud_plugins/raw/f68222070db0521a6ac03f6cf07c7f6e7bd77429/integration_pdfcraft/integration_pdfcraft.tar.gz \
    /tmp/craft-plugins/integration_pdfcraft.tar.gz

RUN set -eux; \
    for app in integration_wordcraft integration_deckcraft integration_gridcraft integration_pdfcraft; do \
        rm -rf "/usr/src/nextcloud/custom_apps/${app}"; \
        tar -xzf "/tmp/craft-plugins/${app}.tar.gz" -C /usr/src/nextcloud/custom_apps; \
        chown -R www-data:root "/usr/src/nextcloud/custom_apps/${app}"; \
    done; \
    rm -rf /tmp/craft-plugins

# Install Nextcloud entrypoint hooks and SSL wrapper entrypoint
COPY hooks/post-installation/10-craft-apps.sh /docker-entrypoint-hooks.d/post-installation/10-craft-apps.sh
COPY hooks/post-upgrade/10-craft-apps.sh /docker-entrypoint-hooks.d/post-upgrade/10-craft-apps.sh
COPY hooks/before-starting/10-ensure-trusted-domains.sh /docker-entrypoint-hooks.d/before-starting/10-ensure-trusted-domains.sh
COPY scripts/cloudup-entrypoint.sh /usr/local/bin/cloudup-entrypoint.sh

RUN sed -i 's/\r$//' \
        /docker-entrypoint-hooks.d/post-installation/10-craft-apps.sh \
        /docker-entrypoint-hooks.d/post-upgrade/10-craft-apps.sh \
        /docker-entrypoint-hooks.d/before-starting/10-ensure-trusted-domains.sh \
        /usr/local/bin/cloudup-entrypoint.sh \
    && chmod 0755 \
        /docker-entrypoint-hooks.d/post-installation/10-craft-apps.sh \
        /docker-entrypoint-hooks.d/post-upgrade/10-craft-apps.sh \
        /docker-entrypoint-hooks.d/before-starting/10-ensure-trusted-domains.sh \
        /usr/local/bin/cloudup-entrypoint.sh

EXPOSE 80 443

ENTRYPOINT ["/usr/local/bin/cloudup-entrypoint.sh"]
CMD ["apache2-foreground"]
