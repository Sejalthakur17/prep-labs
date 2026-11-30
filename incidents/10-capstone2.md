# Incident 10: Capstone 2 - nginx will not start (invalid config line)

**Date:** Sat 28 Nov 2026 (times below are UTC)
**Host:** lab1 (Ubuntu, AWS EC2)
**Type:** Capstone ticket (fault injected by my own script)
**Status:** Resolved and verified

**Blindness note:** This ticket was not fully blind. The injecting script printed `Job for nginx.service failed...` on my terminal, which gave the fault away. I have since silenced the script's output for later tickets. I still followed the full method (reproduce, find the layer, read logs, one change, verify) so the diagnosis, fix, reply and KB article are real practice.

---

## Summary

nginx would not start because line 1 of `/etc/nginx/sites-enabled/default` contained an invalid directive, `this_is_a_typo;`. nginx tests its configuration before starting, the test failed, and no web server was running, so the website was unreachable. I removed that one line, confirmed `nginx -t` passed, started nginx, and verified from the server and from outside. Time from fault (05:44:26) to verified fix (05:50:01) was about 6 minutes.

## Symptom (as a customer would say it)

"Our website is down and will not load."

## Environment

- Ubuntu on EC2 (instance `lab1`), nginx 1.28.3 managed by systemd
- Site config: `/etc/nginx/sites-enabled/default`

## Timeline

| # | Time (UTC) | Command | What I saw | What I concluded |
|---|------------|---------|-----------|------------------|
| 1 | 05:44:26 | `sudo ./breakit.sh 3` | Terminal printed `Job for nginx.service failed...` | The script's own output exposed an nginx start failure (not blind). Fault injected at 05:44:26 |
| 2 | ~05:44:39 | `systemctl status nginx.service` | `failed`; pre-start `nginx -t` exited with status 1; log line `unknown directive "this_is_a_typo" in /etc/nginx/sites-enabled/default:1` | The service never started. The cause is in the config, and the log names the file and line |
| 3 | 05:44-05:48 | `journalctl -xeu nginx.service` | Same `[emerg]` line, start job failed | Confirms the status output; no other error hidden |
| 4 | 05:44-05:48 | `curl -I http://203.0.113.10` (from my Mac) | `curl: (7) Failed to connect ... port 80 after 47 ms` | A fast failure means the connection was refused, so nothing is listening. A timeout would have pointed to the security group |
| 5 | 05:44-05:48 | `systemctl restart` (no unit name), then `systemctl restart nginx.service` without `sudo` | `Too few arguments`, then a password prompt | My typing mistakes; no change was made. On EC2 the `ubuntu` user normally has no password, so the prompt is a dead end. Use `sudo` |
| 6 | 05:44-05:48 | `sudo systemctl restart nginx.service` | Failed again with the same error | Hypothesis "transient failure, a restart will fix it" rejected: the config is still invalid |
| 7 | 05:48:30 | `sudo nginx -t` and `sudo head -5 /etc/nginx/sites-enabled/default` | `unknown directive "this_is_a_typo" ... :1`; line 1 of the file is `this_is_a_typo;` | **Root cause confirmed two ways:** the test output and the file itself |
| 8 | 05:48-05:49 | `sudo sed -i --follow-symlinks '1d' /etc/nginx/sites-enabled/default`, then `head -3`, then `sudo nginx -t` | File now starts with the `##` comment; `syntax is ok`, `test is successful` | One change applied; config proven valid before I started nginx |
| 9 | 05:49:35 | `sudo systemctl start nginx`, `systemctl status nginx --no-pager`, `curl -I localhost` | `active (running)`; `200 OK` | Fixed on the server |
| 10 | 05:50:01 | `curl -I http://203.0.113.10` (from my Mac) | `200 OK` | Fixed from outside too |
| 11 | 05:50:36 | `sudo cat /root/.fault`, `sudo /root/restore.sh`, `curl -I localhost` | Fault record `6 2026-11-28T05:44:26Z`; restore ran cleanly; `200 OK` | My diagnosis matched the injected fault; system back to baseline |

Times come from `Date:` headers and systemd timestamps. Rows with a range were run between the two timestamps around them.

## Time limits

| Phase | Limit | Actual |
|-------|-------|--------|
| Diagnose and fix | 45 min | about 5 min (05:44:26 to 05:49:35), verified from outside at 05:50:01 |
| Customer reply | 20 min | about 10-15 min (reviewing and editing the draft) |
| Internal note / KB | 20 min | about 10-15 min (reviewing and editing the draft) |

## Root cause

An invalid line, `this_is_a_typo;`, was at line 1 of `/etc/nginx/sites-enabled/default`. nginx runs a configuration test (`nginx -t`) before it starts. The test failed, so systemd reported the service as failed and nothing served web traffic. In this exercise my own script added the line. In a real ticket I would ask the customer what they changed just before the outage, because a recent config edit is the most likely cause.

## Why this became an outage

nginx reads its whole configuration at start. One invalid line makes the whole configuration invalid, so nginx refuses to start. A `reload` with a bad config normally keeps the old settings running, but a restart or fresh start does not, which is why the site went down.

## Fix

1. Confirmed the error with `sudo nginx -t` and looked at line 1 of the file (`head -5`)
2. Removed only that line: `sudo sed -i --follow-symlinks '1d' /etc/nginx/sites-enabled/default`
3. Ran `sudo nginx -t` and waited for `syntax is ok` and `test is successful` before starting anything
4. Started nginx: `sudo systemctl start nginx`

## Verification

- `systemctl status nginx --no-pager`: `active (running)`
- `curl -I localhost` on the server: `200 OK`
- `curl -I http://203.0.113.10` from outside: `200 OK`
- Fault record `/root/.fault` read after the fix: `6`, matching my diagnosis

## Hypotheses I checked and ruled out

| Hypothesis | How I checked | Result |
|------------|---------------|--------|
| Temporary failure that a restart fixes | `sudo systemctl restart nginx.service` | Ruled out: failed with the same error |
| Security group or network blocking traffic | `curl` from outside failed in 47 ms (refused, not a timeout) | Ruled out as the cause: nothing was listening |
| Service masked or disabled | `systemctl status`: `Loaded ... enabled` | Ruled out |
| Invalid configuration | `nginx -t`, log line and `head` of the file | **Confirmed** |

## What I got wrong / what I learned

- **The ticket was not blind.** My script printed an nginx error, which told me the layer before I started. I fixed the script so it prints nothing.
- **I typed `systemctl restart` with no unit, then without `sudo`.** On EC2, use `sudo systemctl ...`; the password prompt cannot be answered.
- **Restarting did not help.** When the log already names the file and line, fix the cause; do not retry the same action.
- **Test before you start.** `nginx -t` should pass before any start, restart or reload.
- **`sed -i` and symlinks.** `sites-enabled/default` is a symlink. Plain `sed -i` would replace it with a regular file, so I used `--follow-symlinks`.
- **Pager tip.** `journalctl -xeu` opens a pager; use `--no-pager -n 30` to print and return to the prompt.
- **Backups go outside nginx's include folders.** nginx loads every file in `sites-enabled/`, so a leftover `default.bak` there becomes a second configuration. I noticed this when reviewing my KB article after the incident, and moved the backup step to `~/default.bak`.

## Prevention (what I would recommend to a customer)

- Always run `sudo nginx -t && sudo systemctl reload nginx` instead of a bare restart
- Keep a backup before editing config, stored outside nginx's include folders: `sudo cp /etc/nginx/sites-enabled/default ~/default.bak`
- Keep config files in version control so a bad change is easy to find and undo
- Add an external check that alerts when the site stops returning `200`