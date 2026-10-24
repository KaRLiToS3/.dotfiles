# Firewall con iptables

## Problema

No había firewall: `/etc/iptables/*.rules` eran los ficheros vacíos por defecto
(todo `ACCEPT`) y `iptables.service` no estaba activado. El portátil se conecta
a WiFi públicas (ASK4, eduroam), así que cualquier servicio que escuchase en
`0.0.0.0` quedaba expuesto.

## Solución

[`install/firewall_rules.sh`](../install/firewall_rules.sh) aplica un firewall
stateful (entrada y reenvío cerrados, salida abierta), lo guarda en
`/etc/iptables/ip{,6}tables.rules` y activa `iptables.service` y
`ip6tables.service` para que se cargue al arrancar.

Qué deja pasar, además de `lo`, conexiones establecidas y ping:

| Regla | Por qué |
|---|---|
| ICMPv6 + DHCPv6 (546/udp desde `fe80::/10`) | Sin ICMPv6 no funciona el descubrimiento de vecinos/router y se rompe IPv6. |
| Todo lo que entra por `vmnet+`, `docker0`, `br-+` | Las VMs de VMware y los contenedores de Docker pueden hablar con el host. Son redes locales, inaccesibles desde fuera. |
| DHCP (67/udp) y DNS (53) en `enp108s0` | La conexión `raspberry` de NetworkManager es `shared`: su dnsmasq da IP y DNS a la Raspberry. |
| `FORWARD` desde `10.42.0.0/24` + establecidas | Internet compartido con la Raspberry. Con nftables, el `accept` de la tabla `nm-shared-*` de NetworkManager no evita el `DROP` de iptables. |

Y bloquea una cosa que `INPUT` no cubre:

| Regla | Por qué |
|---|---|
| `DOCKER-USER`: `DROP` de conexiones nuevas desde `wlo1` | Los puertos publicados de Docker (`-p 8080:80`) van por `FORWARD` a través de las cadenas de Docker y se saltan `INPUT`. Sin esto, levantar una base de datos con `-p 5432:5432` la expone a toda la WiFi. Docker nunca toca `DOCKER-USER` y salta a ella antes que a sus reglas. Desde el portátil y la Raspberry se sigue accediendo. |

SSH/HTTP/HTTPS y la IP de confianza están comentados en el script; descomentar
si hacen falta.

Detalles:

- **Sólo se vacía la tabla `filter`**: en `nat` están el NAT de Docker y, si
  NetworkManager usase el backend iptables, el masquerade de la Raspberry.
- **El vaciado borra las cadenas de Docker** (`DOCKER`, `DOCKER-USER`,
  `DOCKER-FORWARD`...), así que el script reinicia `docker.service` al final para
  que las recree. Los contenedores sin política de reinicio se quedan parados.
- **Se guarda con `iptables-save -t filter` antes de reiniciar Docker**, para que
  sus reglas no acaben en `iptables.rules`. Al arrancar, `iptables.service` corre
  antes de `network-pre.target` y Docker añade las suyas después.
- **No hacer `systemctl restart iptables`** con Docker activo: borra sus reglas.
  Volver a ejecutar el script en su lugar.
- **`DOCKER-USER` se guarda en `iptables.rules`** sin el salto desde `FORWARD`:
  al arrancar, Docker encuentra la cadena ya creada, conserva la regla y añade
  el salto él mismo.
- **Si la WiFi cambia de nombre** (otra tarjeta, USB tethering), ajustar
  `WIFI_IF` en el script; la regla de `DOCKER-USER` sólo cubre esa interfaz.

## Comandos

```bash
sudo bash ~/.dotfiles/install/firewall_rules.sh   # aplicar y guardar
sudo iptables -S                                  # reglas activas (IPv4)
sudo ip6tables -S                                 # reglas activas (IPv6)
sudo iptables -L INPUT -v -n                      # con contadores de paquetes
```

Para quitar el firewall de forma temporal:

```bash
sudo iptables -P INPUT ACCEPT && sudo iptables -P FORWARD ACCEPT && sudo iptables -F INPUT
```
