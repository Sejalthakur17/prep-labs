# apt update fails with "Temporary failure resolving" while the network works

## Title

`apt update` fails with `Temporary failure resolving`: the interface's DNS server does not answer

## Environment

- Ubuntu Server (tested on 26.04 LTS), AWS EC2
- Name resolution through `systemd-resolved`, DNS server supplied by DHCP

## Symptom

- `sudo apt update` prints `Ign:` and `Err:` lines and messages like `Temporary failure resolving 'security.ubuntu.com'`.
- The last lines may still say `N packages can be upgraded`. That comes from old cached lists and does not mean the update worked.
- `ping -c2 1.1.1.1` works, but `ping -c2 example.com` prints `Temporary failure in name resolution`.
- `resolvectl query example.com` prints `resolve call failed: All attempts to contact name servers or networks failed`.

## Cause

The DNS server configured for the network interface does not answer, so no name can be looked up. In the example this article is based on, `ens5` had been set by hand to `192.0.2.1` (an address from a range reserved for documentation, which nothing answers on). The DHCP lease named a different server, `172.31.0.2`.

Not every `apt` failure is this problem. Check the message first:

1. `Temporary failure resolving '<name>'`: this article.
2. `No space left on device`, or `Error: You don't have enough free space in /var/cache/apt/archives/`: a full disk, see [01-disk-full-root.md](01-disk-full-root.md).
3. A long wait ending in `Connection timed out` to an address: a firewall or routing problem, not name lookup.

## Solution

1. Separate network from names.

```bash
ping -c2 1.1.1.1
ping -c2 example.com
```

If the address works and the name fails, continue. If both fail, the problem is the network, not DNS.

2. Look at what the interface uses.

```bash
resolvectl status
```

Find the `Current DNS Server` for the main interface (here `ens5`) and note it.

3. Test that server directly, and compare with a known-good one.

```bash
dig @<server-from-step-2> example.com +time=2 +tries=1
dig @1.1.1.1 example.com +time=2 +tries=1
```

If the first times out and the second answers, the configured server is dead and DNS in general is fine.

4. Find out what the network assigned.

```bash
cat /run/systemd/netif/leases/*
```

Look at the `DNS=` line. If it differs from step 2, the live setting is an override. (The file says `Do not parse`: read it by eye, do not build scripts on it.)

5. Remove the override. Do not hard-code another server.

```bash
sudo resolvectl revert <interface>
resolvectl status <interface>
```

On the test machine the DHCP server came back at once. A moment later the output also showed `Current DNS Server`.

## Verification

1. `resolvectl status <interface>` shows the DHCP-supplied server (here `172.31.0.2`).
2. `sudo apt update` prints `Hit:` lines and no errors.
3. Repeat the task the customer actually reported (an install or upgrade), and check free space:

```bash
df -h /
```

## Notes

- `resolvectl query` can answer from the local cache (`Data from: cache`), so a successful query is not enough proof. A clean `apt update` is.
- `apt update` that prints only `Hit:` lines has nothing to download, so it will not reveal a disk problem. Installs and upgrades will.
- `apt` compares the download size with the free space in `/var/cache/apt/archives/` before it downloads. On the test machine it refused a 50.6 MB upgrade with 30M free and changed nothing (one observation).
- Do not edit `/etc/resolv.conf`; it is a stub managed by `systemd-resolved`.
- Do not "fix" it by setting a public DNS server. It hides the fault and replaces the server the network intends the machine to use.
- A runtime override like this is normally lost on reboot (general knowledge, not tested here). If the wrong server returns after a reboot, look for a persistent source such as `/etc/netplan/`.
- If the DHCP server does not come back after `revert`, `sudo networkctl reconfigure <interface>` should make it re-read the lease (not tested here).

## Prevention

- Add a monitor that resolves a name from the server every few minutes and alerts on failure.
- Let DHCP or the managed network configuration provide DNS servers; avoid manual per-interface changes.
- Test a software update after any network change.
- Alert on disk usage at about 80%.
