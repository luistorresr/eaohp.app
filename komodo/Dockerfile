FROM moghtech/komodo-core:latest

# Custom favicon and logo assets
COPY branding/favicon.ico           /app/frontend/favicon.ico
COPY branding/favicon-32x32.png     /app/frontend/favicon-96x96.png
COPY branding/apple-touch-icon.png  /app/frontend/apple-touch-icon.png
COPY branding/logo.jpg.webp         /app/frontend/eaohp-logo.webp

# Patch index.html: browser tab title, PWA meta, remove SVG favicon entry
RUN sed -i \
    -e 's|<title>Komodo</title>|<title>EAOHP</title>|g' \
    -e 's|content="Komodo"|content="EAOHP"|g' \
    -e 's|<link rel="icon" type="image/svg+xml" href="/favicon.svg" />||g' \
    /app/frontend/index.html

# Patch manifest.json: PWA app name
RUN sed -i \
    -e 's|"name": "Komodo"|"name": "EAOHP"|g' \
    -e 's|"short_name": "Komodo"|"short_name": "EAOHP"|g' \
    /app/frontend/manifest.json

# Patch compiled JS bundles:
#   "Komodo"  — login page heading
#   "KOMODO"  — sidebar nav label
#   /komodo-512x512.png — logo <img> src on both login page and sidebar
RUN find /app/frontend/assets -name '*.js' -exec sed -i \
    -e 's|"Komodo"|"EAOHP"|g' \
    -e 's|"KOMODO"|"EAOHP"|g' \
    -e 's|/komodo-512x512\.png|/eaohp-logo.webp|g' \
    {} \;
