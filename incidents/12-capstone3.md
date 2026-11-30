# Incident 12: Capstone 3 - software updates fail (dead DNS server, then a nearly full disk)

**Dates:** Sat 28 Nov 2026 (DNS fault, run 1) and Sun 29 Nov 2026 (disk fault, repeat run). Times are UTC.
**Written up:** Sun 29 Nov 2026 (the work itself was done on the dates above)
**Host:** lab1 (Ubuntu 26.04, AWS EC2)
**Type:** Capstone ticket, combination fault (two faults injected by my own script)
**Status:** DNS fault diagnosed, fixed and verified. Disk fault confirmed on a repeat run, but not traced to its source: the restore script cleared it, not a diagnosis of mine (see "Second fault").
**Gate 4 status:** First attempt. Diagnose and fix took about 15 minutes in total by my own estimate (not recorded at the time), and it was not cold-start. A timed combination run is still to be done (see "What I got wrong / what I learned").

**Blindness note:** This ticket was not blind. I knew in advance that the two faults were a DNS fault and a disk fault. I did not know the details (which DNS server, how full), and the script printed nothing.

---

## Summary

`apt update` failed with `Temporary failure resolving` for every Ubuntu server, although `ping 1.1.1.1` worked. The interface `ens5` had its DNS server set to `192.0.2.1`, which never answers. The DHCP lease said the right server was `172.31.0.2`, so the live setting was a manual override. `sudo resolvectl revert ens5` fixed it, and `apt update` then contacted all four sources without errors.

The ticket also included a second fault. On a repeat run, `df -h /` showed `/` at 100% with 30M free. With DNS already reverted, `apt upgrade` planned 15 packages (50.6 MB) and stopped with `Error: You don't have enough free space in /var/cache/apt/archives/`. After the restore script removed the pad file, the same upgrade completed.

## Symptom (as a customer would say it)

"Software updates and installs on the server are failing."

## Environment

- Ubuntu 26.04 (resolute) on EC2 (instance `lab1`), root disk 6.7G
- Name resolution through `systemd-resolved`; `ens5` gets its address and DNS server from DHCP
- Also present: the `docker0` bridge (no DNS scope)

## Run 1 (Sat 28 Nov): the DNS fault

Times were not recorded for most commands. The `dig` reply (06:43:01) and the final `curl` (06:47:10) carry their own timestamps; the fix was applied between them.

| # | Command | What I saw | What I concluded |
|---|---------|-----------|------------------|
| 1 | `sudo apt update` | `Ign:` and `Err:` lines, `Temporary failure resolving 'security.ubuntu.com'` and the same for `ap-south-1.ec2.archive.ubuntu.com`, all four suites failing; the last lines still said `15 packages can be upgraded` | The error is about names, not downloads. The "15 packages" line comes from the old cached lists, not from this run |
| 2 | `ping -c2 1.1.1.1` | 2 of 2 replies, 0% loss, about 0.78 ms | The network path works |
| 3 | `ping -c2 example.com` | `Temporary failure in name resolution` | Names fail while addresses work: the problem is DNS |
| 4 | `resolvectl status` | `Global`: `resolv.conf mode: stub`; `ens5`: `Current DNS Server: 192.0.2.1`; `docker0`: no scopes | The interface uses a server that looks wrong: `192.0.2.1` is in a range reserved for documentation, not a real resolver |
| 5 | `resolvectl query example.com` | `resolve call failed: All attempts to contact name servers or networks failed` | The resolver cannot get an answer from that server |
| 6 | `which dig nslookup` (both installed), then `dig @192.0.2.1 example.com +time=2 +tries=1` | `communications error ... timed out`, `no servers could be reached` | The configured server is dead |
| 7 | `dig @1.1.1.1 example.com +time=2 +tries=1` (06:43:01) | `NOERROR`, two A records (172.66.147.243, 104.20.23.154), query time 1 ms | DNS works elsewhere: not an internet or general DNS outage |
| 8 | `cat /run/systemd/netif/leases/*` | `DNS=172.31.0.2`, `ROUTER=172.31.0.1`, `DOMAINNAME=ap-south-1.compute.internal` | This is the server the cloud network assigned. It differs from the live setting, so the live setting is an override |
| 9 | `resolvectl status: ens5` | `Unknown command verb 'status:'` | My typo (stray colon). No change made |
| 10 | `resolvectl status ens5` (run twice) | Still `192.0.2.1` both times | Confirms the fault is still in place before I change anything |
| 11 | `sudo resolvectl revert ens5`, then `resolvectl status ens5` twice | First read: `DNS Servers: 172.31.0.2` but no `Current DNS Server` line; second read: `Current DNS Server: 172.31.0.2` | One change applied. The interface took the DHCP value back by itself |
| 12 | `resolvectl query example.com` | Four addresses (two A, two AAAA) in 985 us, `Data from: cache` | Not proof on its own: the answer came from the local cache, not from a fresh lookup |
| 13 | `sudo apt update` | Four `Hit:` lines, no errors, `15 packages can be upgraded` | Real proof: all four sources are reachable by name again |
| 14 | `curl -I http://localhost` (06:47:10) | `200 OK` | The web server was not affected |
| 15 | `cat /root/.fault`, then `sudo ~/restore-combo.sh`, then `sudo cat /root/.fault` | `Permission denied`, then `No such file or directory` | I ran `cat` without `sudo`, and the restore script deleted the record before I read it |

In run 1 I never checked the disk: I did not run `df -h`, and `apt update` with only `Hit:` lines has nothing to write, so it could not have shown a disk problem.

## Run 2 (Sun 29 Nov, 17:11 UTC): the disk fault

| # | Command | What I saw | What I concluded |
|---|---------|-----------|------------------|
| 1 | `sudo ~/breakit-combo.sh` | No output | Both faults injected (I knew this) |
| 2 | `sudo cat /root/.fault` | `combo 2026-11-29T17:11:51Z ens5` | The record has no `pad=` field, so I ran the first version of the script. It cannot tell me whether the pad was created |
| 3 | `df -h /` | Size 6.7G, used 6.6G, avail 30M, 100% | The disk fault exists: only 30 MiB free, as the script intends |
| 4 | `sudo resolvectl revert ens5` | No output | DNS fixed first, because I already knew that fault |
| 5 | `sudo apt upgrade` | Plan: 15 packages, download 50.6 MB, then `Error: You don't have enough free space in /var/cache/apt/archives/.` | The second symptom: the download needs about 51 MB and only 30M is free, so apt refused before downloading anything |
| 6 | `sudo ~/restore-combo.sh` | No output | The first version of the restore script prints nothing. It removed the pad file |
| 7 | `sudo apt upgrade`, answer `y` | Fetched 50.6 MB, unpacked and set up all 15 packages, initramfs regenerated, `needrestart`: running kernel up to date, no services, containers, user sessions or VM guests need a restart | The upgrade works once the space is back |
| 8 | `df -h /` (run afterwards) | Size 6.7G, used 3.6G, avail 3.1G, 54% | Space is back to the normal baseline |
| 9 | `curl -I http://localhost` (17:27:35 GMT) | `200 OK` | The web server works after the upgrade |

## Time limits

| Phase | Limit | Actual |
|-------|-------|--------|
| Diagnose and fix | 45 min | about 15 min in total (my estimate from memory, not recorded at the time; split over two runs). The only timestamps cover run 2: fault injected 17:11:51, last `curl` 17:27:35 (15 min 44 s, including the full upgrade) |
| Customer reply | 20 min | Not timed |
| Internal note / KB | 20 min | Not timed |

## Root causes

1. **DNS (confirmed, run 1).** The DNS server configured on `ens5` was `192.0.2.1`, which does not answer. It differed from the DHCP-supplied server `172.31.0.2`. Every lookup timed out, so `apt` could not find any Ubuntu server by name, even though the connection worked.
2. **Disk (confirmed, run 2; source not traced).** `/` was at 100% with 30M free, less than the 50.6 MB the upgrade needs to download. In this exercise the script created the pad file. I did not look for the file.

In both cases my own script made the change. In a real ticket I would ask what changed on the server's network settings and what filled the disk.

## Second fault: what I did and did not do

I saw the symptom and measured the effect (`df`, the `apt` error). I did not:

- run `du` or `find` to locate what was using the space (I knew from reading my own script)
- run `df -h /` straight after the restore (I ran it later, at about 17:27 UTC: 54% used, 3.1G free)
- see the DNS and disk symptoms in one run in order (DNS in run 1, disk in run 2)

The disk fix was the restore script removing the pad file. It was not a diagnosis of mine.

## Fix

1. DNS: compared the live setting with the DHCP lease, then `sudo resolvectl revert ens5`
2. Disk: freed space (here by the restore script; in a real ticket, find the large file as in Capstone 1, check what it is and that nothing holds it open, then remove it)
3. Re-ran the customer's task (`apt upgrade`) to completion

I did not edit `/etc/resolv.conf` (it is a stub managed by `systemd-resolved`) and I did not set a public DNS server. That would have hidden the fault and replaced the server AWS intends this machine to use.

## Verification

- `resolvectl status ens5`: `Current DNS Server: 172.31.0.2`
- `sudo apt update`: four `Hit:` lines, no errors
- `sudo apt upgrade`: 15 packages upgraded; `needrestart` reports the kernel up to date and nothing to restart
- `df -h /` after the upgrade: 3.6G used, 3.1G available, 54%
- `curl -I http://localhost`: `200 OK` (run 1 at 06:47:10 UTC, and again after the upgrade at 17:27:35 GMT on 29 Nov)

## Hypotheses I checked and ruled out

| Hypothesis | How I checked | Result |
|------------|---------------|--------|
| The network is down | `ping -c2 1.1.1.1` | Ruled out: 0% loss |
| DNS is down for the whole internet | `dig @1.1.1.1 example.com` | Ruled out: answered in 1 ms |
| The Ubuntu mirrors are unreachable | The errors say `resolving`, which happens before any connection | Ruled out as the cause |
| The configured DNS server is dead | `dig @192.0.2.1 ...` timed out | **Confirmed** |
| The setting differs from what DHCP assigned | Lease file `DNS=172.31.0.2` against `192.0.2.1` in `resolvectl status` | **Confirmed** |
| The disk is too full for the update | `df -h /` (30M free), `apt upgrade` error about free space in `/var/cache/apt/archives/` | **Confirmed** (run 2) |

## What I got wrong / what I learned

- **I tested only `apt update` in run 1.** The customer said installs and updates fail. After the first fix I should have retried the real task (an upgrade) and run `df -h /`. The upgrade was the test that showed the second fault.
- **`apt update` with only `Hit:` lines cannot show a disk fault.** It has nothing to write. `apt upgrade` checks free space before it downloads, and refused cleanly here instead of failing half-way through an install.
- **I lost the fault record in run 1.** I ran `cat /root/.fault` without `sudo`, then ran the restore script, which deleted the file.
- **I ran the first versions of both scripts, twice.** Their record has no pad status, and the restore prints nothing. The committed versions record the pad result and keep the record as `/root/.fault.last`.
- **I did not trace the disk fault.** Next time: `df -h`, then `sudo du -xh / --max-depth=1 | sort -h | tail`, then `find`, as in Capstone 1.
- **This attempt was not timed at the time.** I did not record when the diagnosis started or finished. The 15-minute figure is my estimate from memory, so it is weaker evidence than the timed runs. A timed, cold-start combination run is still to be done.
- **The "15 packages can be upgraded" line is stale** while the lists cannot be refreshed.
- **A cache answer is weak proof.** `resolvectl query` said `Data from: cache`. The clean `apt update` was the real check.
- **Typo:** `resolvectl status: ens5` needs a space and no colon.
- **Lease file:** it says `Do not parse`. Reading it by eye is fine; a script should not depend on it.

## Not checked

- Whether the DNS override is also set in a persistent place such as `/etc/netplan/`. A runtime override should normally be lost on reboot (general knowledge, not tested).
- Whether `revert` alone is always enough. Here the DHCP value came back by itself. I did not test `networkctl reconfigure ens5`.

## Prevention (what I would recommend to a customer)

- Add a monitor that tests name resolution from the server (resolve one name every few minutes and alert on failure)
- Do not hand-edit per-interface DNS settings; let DHCP or the managed network configuration provide them
- Alert on disk usage at about 80%, and rotate logs
- After any network or storage change, test a software update