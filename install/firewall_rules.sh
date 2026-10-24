#!/bin/bash
# Stateful firewall: block everything incoming/forwarded, allow everything outgoing.
# Adapted to this laptop: Docker, VMware and internet sharing to the Raspberry over Ethernet.
# Usage: sudo bash install/firewall_rules.sh
set -euo pipefail
PATH=/sbin:/usr/sbin:$PATH

if [[ $EUID -ne 0 ]]; then
    echo "❌ This script must be run as root. Please use sudo." >&2
    exit 1
fi

# Ethernet shared with the Raspberry (NetworkManager connection "raspberry", method shared)
PI_IF="enp108s0"
PI_NET="10.42.0.0/24"
# WiFi: the untrusted side (public networks like ASK4 or eduroam)
WIFI_IF="wlo1"

# Clean and delete all existing rules and chains of the filter table.
# nat and mangle are left alone: they hold the NAT of Docker and NetworkManager.
iptables -t filter -F
iptables -t filter -X
ip6tables -t filter -F
ip6tables -t filter -X

# Block all incoming and forward connections, allow all outgoing
iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT ACCEPT
ip6tables -P INPUT DROP
ip6tables -P FORWARD DROP
ip6tables -P OUTPUT ACCEPT

# Allow local interface
iptables -A INPUT -i lo -j ACCEPT
ip6tables -A INPUT -i lo -j ACCEPT

# Do not touch already established connections
iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
ip6tables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

# Allow PING. ICMPv6 is mandatory for IPv6 (neighbor and router discovery)
iptables -A INPUT -p icmp -j ACCEPT
ip6tables -A INPUT -p ipv6-icmp -j ACCEPT

# DHCPv6 replies from the router (networks that hand out IPv6 via DHCP)
ip6tables -A INPUT -s fe80::/10 -p udp --sport 547 --dport 546 -j ACCEPT

# Local virtual networks: VMware VMs and Docker containers can reach the host
iptables -A INPUT -i vmnet+ -j ACCEPT
iptables -A INPUT -i docker0 -j ACCEPT
iptables -A INPUT -i br-+ -j ACCEPT

# Internet sharing to the Raspberry: DHCP and DNS (NetworkManager's dnsmasq) and forwarding out
iptables -A INPUT -i "$PI_IF" -p udp --dport 67 -j ACCEPT
iptables -A INPUT -i "$PI_IF" -s "$PI_NET" -p udp --dport 53 -j ACCEPT
iptables -A INPUT -i "$PI_IF" -s "$PI_NET" -p tcp --dport 53 -j ACCEPT
iptables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A FORWARD -i "$PI_IF" -s "$PI_NET" -j ACCEPT

# Ports published by Docker (-p 8080:80) go through FORWARD, not INPUT, so the rules above
# don't cover them. Block new connections from the WiFi to containers; Docker never touches
# DOCKER-USER and jumps to it before its own rules. Access from the laptop and the Pi still works.
iptables -N DOCKER-USER
iptables -A DOCKER-USER -i "$WIFI_IF" -m conntrack --ctstate NEW -j DROP

# Open the ports SSH, HTTP, HTTPS for all if needed (nothing listens on them right now)
# iptables -A INPUT -p tcp --dport 22 -j ACCEPT
# iptables -A INPUT -p tcp --dport 80 -j ACCEPT
# iptables -A INPUT -p tcp --dport 443 -j ACCEPT

# If necessary, you can allow all incoming connections from a specific IP address
# iptables -A INPUT -s 192.168.10.101 -j ACCEPT

# Save only the filter table so iptables.service / ip6tables.service load it at boot
iptables-save -t filter > /etc/iptables/iptables.rules
ip6tables-save -t filter > /etc/iptables/ip6tables.rules
systemctl enable iptables.service ip6tables.service

# The flush above deleted Docker's chains: restart it so it recreates them
# (after saving, so Docker's rules don't end up in iptables.rules)
if systemctl is-active --quiet docker.service; then
    echo "Restarting Docker to restore its rules..."
    systemctl restart docker.service
fi

echo "✅ Firewall applied and saved to /etc/iptables/"
