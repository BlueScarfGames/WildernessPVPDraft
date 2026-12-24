# Builds the browser game, then serves it and runs the match server.
FROM debian:bookworm-slim AS build
ARG V=4.4.1
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates wget unzip libfontconfig1
RUN wget -q https://github.com/godotengine/godot/releases/download/$V-stable/Godot_v$V-stable_linux.x86_64.zip \
 && unzip -q Godot_v*.zip && mv Godot_v$V-stable_linux.x86_64 /usr/local/bin/godot && rm Godot_v*.zip
RUN wget -q -O t.tpz https://github.com/godotengine/godot/releases/download/$V-stable/Godot_v$V-stable_export_templates.tpz \
 && mkdir -p /root/.local/share/godot/export_templates/$V.stable \
 && unzip -q -j t.tpz 'templates/web_nothreads_*' -d /root/.local/share/godot/export_templates/$V.stable && rm t.tpz
COPY . /game
# Any script error stops the build, so a broken game never goes live.
RUN mkdir /srv/web && { godot --headless --path /game --import; godot --headless --path /game --export-release Web /srv/web/index.html; } > /tmp/godot.log 2>&1; \
 cat /tmp/godot.log; ! grep -qE "SCRIPT ERROR|Parse Error" /tmp/godot.log && test -f /srv/web/index.wasm

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends libfontconfig1
COPY --from=caddy:2 /usr/bin/caddy /usr/bin/caddy
COPY --from=build /usr/local/bin/godot /usr/local/bin/godot
COPY --from=build /game /game
COPY --from=build /srv/web /srv/web
COPY Caddyfile /etc/Caddyfile
CMD sh -c 'while true; do godot --headless --path /game -- --server; sleep 2; done & exec caddy run --config /etc/Caddyfile --adapter caddyfile'
