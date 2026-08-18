#!/usr/bin/env bash
set -euo pipefail

# Systm configuration for Kubernetes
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

# Kubernetes
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.36/deb/Release.key | \
gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

echo \
    "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.36/deb/ /" | \
    tee /etc/apt/sources.list.d/kubernetes.list

apt update && apt install -y kubelet kubeadm kubectl && apt-mark hold kubelet kubeadm kubectl

systemctl enable --now kubelet

echo "Kubernetes installed successfully."