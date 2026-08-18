#!/usr/bin/env bash
set -euo pipefail

if [ -z "$K3S_SERVER_IP" ]; then
  echo "K3S_SERVER_IP is not set. Please set it before running the script."
  exit 1
fi

systemctl disable --now ufw

# System configuration for Kubernetes
swapoff -a
sed -i '/swap/s/^/#/' /etc/fstab

modprobe bridge
modprobe br_netfilter

echo "br_netfilter" >> /etc/modules-load.d/br_netfilter.conf
echo "br_netfilter" >> /etc/modules

cat >> /etc/sysctl.conf << EOF
net.ipv4.ip_forward=1
net.bridge.bridge-nf-call-iptables=1
#net.bridge.bridge-nf-call-ipv6tables=1
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
EOF

sysctl -p /etc/sysctl.conf

apt update && apt install -y ca-certificates curl apt-transport-https ca-certificates gpg

install -m 0755 -d /etc/apt/keyrings

curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc && chmod a+r /etc/apt/keyrings/docker.asc

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" | \
  tee /etc/apt/sources.list.d/docker.list > /dev/null

# Containerd
apt update && apt install containerd.io

mkdir -p /etc/containerd && containerd config default | tee /etc/containerd/config.toml > /dev/null

cat > /etc/crictl.yaml <<EOF
runtime-endpoint: unix:///var/run/containerd/containerd.sock
image-endpoint: unix:///var/run/containerd/containerd.sock
timeout: 0
debug: false
pull-image-on-create: false
EOF

sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml

systemctl enable containerd && systemctl start containerd

# k3s
# https://github.com/cilium/cilium/issues/36482#issuecomment-2533710313
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="server \
  --cluster-cidr=10.244.0.0/16 \
  --flannel-backend=none \
  --disable local-storage \
  --disable-kube-proxy \
  --disable-network-policy \
  --disable traefik \
  --tls-san $K3S_SERVER_IP \
  --node-external-ip $K3S_SERVER_IP \
  --advertise-address $K3S_SERVER_IP \
  --write-kubeconfig-mode 644" sh -

mkdir ~/.kube

cp /etc/rancher/k3s/k3s.yaml ~/.kube/config

tee -a /etc/rancher/k3s/config.yaml <<EOF
disable:
  - servicelb
EOF

echo "k3s installed successfully."