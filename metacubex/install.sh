#!/usr/bin/env bash
set -euo pipefail

mkdir metacubex && cd metacubex && touch docker-compose.yml

cat > docker-compose.yml <<EOF
services:
  metacubexd:
    image: ghcr.io/metacubex/metacubexd-server:latest
    restart: unless-stopped
    network_mode: host
    cap_add:
      - NET_ADMIN
    devices:
      - '/dev/net/tun:/dev/net/tun'
    environment:
      CONTROL_TOKEN: '50YT0A41OyXFluOtA6D6rA0jKvKvAVy1hUAscj9vpFfatcMoaYbPChZ2AazpelVs'
      CLASH_SECRET: '$CLASH_SECRET'
    volumes:
      - 'metacubexd-data:/data'
EOF

docker compose up -d

echo "MetacubeX installed successfully."