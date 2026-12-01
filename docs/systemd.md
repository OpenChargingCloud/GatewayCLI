# Installing the gateway as a systemd service

From a clone of this repository to a gateway that starts with the machine,
restarts after a crash, logs to the journal and is typed at over SSH. What
the service does differently from a gateway started in a terminal is in the
README, under [Running under systemd](../README.md#running-under-systemd);
this is the way there, step by step.

Two machines, which may be one: the **build machine**, with the .NET 11 SDK
and Node.js, as for every build of this repository - Windows, Linux or macOS
-, and the **target**, a Linux on x64 with systemd: Debian 13, Ubuntu 24.04
or the like.


## 1. Build it for the target

On the build machine, in the root of the clone:

```
dotnet publish GatewayCLI --configuration Release --runtime linux-x64 --self-contained --output publish/gatewaycli
```

`--self-contained` brings the .NET runtime along, about 130 MB, and the
target needs nothing installed. Without it the output is about 50 MB and the
target needs the .NET 11 runtime (`Microsoft.NETCore.App` 11 - `dotnet
--list-runtimes` shows whether it is there). For a 64-bit ARM board,
`--runtime linux-arm64` instead.

The web interface is built and embedded on the way, so `publish/gatewaycli`
is everything: the program `GatewayCLI` and the assemblies beside it.


## 2. Put it on the target

```
scp -r publish/gatewaycli you@target:
```

and on the target:

```
sudo mkdir -p /opt/gatewaycli
sudo cp -r ~/gatewaycli/. /opt/gatewaycli/
sudo chmod +x /opt/gatewaycli/GatewayCLI
```

The `chmod` is needed where the build machine is Windows: its files arrive
without the executable bit.

Then the public key you will sign in with, from the machine you work at -
your `~/.ssh/id_ed25519.pub`, or what PuTTYgen saves with *Save public key*:

```
scp ~/.ssh/id_ed25519.pub you@target:
sudo mkdir -p /etc/gatewaycli
sudo cp ~/id_ed25519.pub /etc/gatewaycli/you.pub
```


## 3. Write the unit

The gateway writes its own unit, with the command line it is to be started
with:

```
/opt/gatewaycli/GatewayCLI --systemd-unit --any --authorize-ssh-key root=/etc/gatewaycli/you.pub | sudo tee /etc/systemd/system/gatewaycli.service
```

Everything beside `--systemd-unit` goes into the unit's `ExecStart=` as it
is; nothing is started yet, and the paths are not looked at.

- `--any` listens on every address, so that the gateway can be reached from
  elsewhere - the web interface on 2353, the command line over SSH on 22353,
  and the charging stations on 2354 once their server is switched on. Without
  it only the target itself can reach the gateway. With it the sign-in to the
  web interface crosses the network in the clear, unless the gateway speaks
  HTTPS or sits behind a proxy it believes - see [Building and
  running](../README.md#building-and-running) in the README. Until one of
  them is set up, leave `--any` out and reach the web interface through an
  SSH tunnel of the target's own OpenSSH:
  `ssh -L 2353:127.0.0.1:2353 you@target`, then <http://127.0.0.1:2353/>.
- `--authorize-ssh-key root=...` gives the account `root` your key, so that
  no key is made up for it at the first start.
- `--port`, `--ssh-port`, `--no-ssh` and the rest of `--help` go there as
  well.

A port below 1024 on this command line lets the unit bind it
(`CAP_NET_BIND_SERVICE`). The charging stations' port is in the
configuration file and not on the command line: where it is to be below
1024, see the README.


## 4. Start it

```
sudo systemctl daemon-reload
sudo systemctl enable --now gatewaycli
systemctl status gatewaycli
journalctl -u gatewaycli -f
```

`systemctl status` says *active (running)* once the gateway listens, with its
addresses on the *Status* line. A gateway that could not start - a port that
is taken, a configuration file it refuses - stays *failed*, with the reason
in the journal, and is not started again until somebody repairs it and says
`sudo systemctl restart gatewaycli`.

The first start makes up the account `root` and its password. The password
is not in the journal but in a file only root can read:

```
sudo cat /var/lib/gatewaycli/first-start.txt
sudo rm /var/lib/gatewaycli/first-start.txt
```


## 5. Sign in

```
ssh -p 22353 root@target
```

is the gateway's command line - `help` lists what it can be told, `quit`
leaves it, and the gateway keeps running. The web interface is at
`http://target:2353/` with `--any`, or through the tunnel above without it,
and takes `root` and the password of the first start.

There, under **Configuration**, the charging stations' server is switched on,
the CSMS written down that the gateway connects to, and the stations that may
sign in - see the README from [Connections](../README.md#connections) on.


## 6. Let the stations in

What a firewall on the target has to let through, with ufw:

```
sudo ufw allow 2354/tcp
sudo ufw allow 22353/tcp
sudo ufw allow 2353/tcp
```

2354 for the charging stations, and 2354/udp as well where `http3` is
switched on; 22353 for the command line; 2353 for the web interface, where
it is not reached through a proxy or a tunnel.


## Where things are

| | |
|---|---|
| `/opt/gatewaycli/` | the program; replaced by an update |
| `/etc/gatewaycli/you.pub` | the key given to `root` at every start |
| `/etc/systemd/system/gatewaycli.service` | the unit |
| `/var/lib/gatewaycli/` | everything the gateway keeps: `configuration.json`, the accounts, the certificate store, the SSH host key, its connections (`ocpp-connections/`) and what is held back for a CSMS (`ocpp-buffer/`) |
| `/var/log/gatewaycli/` | its log files, the metrological log among them - what SFTP serves under `/logs` |

The unit runs the gateway as a user systemd makes up for it
(`DynamicUser=yes`), so `/var/lib/gatewaycli` and `/var/log/gatewaycli` are
links into `/var/lib/private/` and `/var/log/private/`, which only root
enters. Back up `/var/lib/private/gatewaycli`.

Most of what is in `configuration.json` is changed on the web interface or at
the command line, at once. Where it is edited by hand, stop the gateway
first, so that it does not write over the edit:

```
sudo systemctl stop gatewaycli
sudo nano /var/lib/gatewaycli/configuration.json
sudo systemctl start gatewaycli
```


## Updating

Build again as in step 1, copy it over as in step 2, and:

```
sudo systemctl stop gatewaycli
sudo rm -rf /opt/gatewaycli
sudo mkdir -p /opt/gatewaycli
sudo cp -r ~/gatewaycli/. /opt/gatewaycli/
sudo chmod +x /opt/gatewaycli/GatewayCLI
sudo systemctl start gatewaycli
```

What it keeps stays where it is. The unit stays as it is, too, unless the
command line is to change: then step 3 again, and `sudo systemctl
daemon-reload` before the start.


## The log

```
journalctl -u gatewaycli -f
journalctl -u gatewaycli -p warning
journalctl -u gatewaycli --since today
```

Each line carries its priority, so `-p warning` finds the warnings and what
is worse. The journal keeps the time. The same lines are in the log files
under `/var/log/gatewaycli`, and on the **Logs** page.

The unit's `# WatchdogSec=30s` is the watchdog: without the `#`, systemd
restarts a gateway that stops answering it.


## Removing it

```
sudo systemctl disable --now gatewaycli
sudo rm /etc/systemd/system/gatewaycli.service
sudo systemctl daemon-reload
sudo rm -rf /opt/gatewaycli /etc/gatewaycli
```

What it kept stays behind until it is removed as well:

```
sudo rm -rf /var/lib/private/gatewaycli /var/log/private/gatewaycli
```
