# nginx fails to start: `unknown directive` in a configuration file

## Title

nginx fails to start: `unknown directive` in a configuration file

## Environment

- Ubuntu Server (tested on 26.04 LTS), AWS EC2
- nginx 1.28.x managed by systemd

## Symptom

- The website is unreachable.
- `curl` from another machine fails immediately with "Couldn't connect" (connection refused), not after a long wait.
- `systemctl status nginx` shows `failed`.
- `systemctl restart nginx` fails with `Job for nginx.service failed because the control process exited with error code`.

## Cause

nginx checks its configuration before it starts. A directive that is misspelled or does not exist (for example a typo) makes that check fail, so nginx does not start. The error message names the file and the line.

## Solution

1. Look at the service state and the error.

```bash
systemctl status nginx --no-pager
```

2. Run the configuration test. It prints the file and line number of the problem.

```bash
sudo nginx -t
```

Example output: `unknown directive "this_is_a_typo" in /etc/nginx/sites-enabled/default:1`

3. Look at the lines around the one it names.

```bash
sudo sed -n '1,10p' /etc/nginx/sites-enabled/default
```

4. Make a backup **outside nginx's include folders**, then fix or remove only that line.

```bash
sudo cp /etc/nginx/sites-enabled/default ~/default.bak
sudo nano /etc/nginx/sites-enabled/default
```

5. Test again. Repeat until you see `syntax is ok` and `test is successful`. Do not start nginx before this passes.

```bash
sudo nginx -t
```

6. Start nginx.

```bash
sudo systemctl start nginx
```

## Verification

1. Confirm the service is running:

```bash
systemctl status nginx --no-pager
```

Expected: `active (running)`.

2. Confirm it answers locally:

```bash
curl -I localhost
```

Expected: `HTTP/1.1 200 OK`.

3. From another machine, run `curl -I http://<server-ip>` and expect `200 OK`.

## Notes

- A fast "connection refused" means nothing is listening. A long wait followed by a timeout usually points to a firewall or security group instead.
- `/etc/nginx/sites-enabled/` often contains symlinks. If you edit with `sed -i`, add `--follow-symlinks`, otherwise `sed` replaces the symlink with a regular file.
- `journalctl -xeu nginx.service --no-pager -n 30` shows the same error if `nginx -t` is not available.
- Restarting again without fixing the file will not help.
- Do not keep backups inside `/etc/nginx/sites-enabled/`. nginx loads every file in that folder (`include /etc/nginx/sites-enabled/*;`), so a leftover `default.bak` becomes a second configuration and can cause conflicts such as duplicate `default_server` errors. If you already left one there, move it out with `sudo mv /etc/nginx/sites-enabled/default.bak ~/`, then run `sudo nginx -t`.

## Prevention

- Run `sudo nginx -t && sudo systemctl reload nginx` for every change.
- Keep a backup before editing config, stored outside the nginx include folders: `sudo cp /etc/nginx/sites-enabled/default ~/default.bak`
- Keep configuration in version control.
- Monitor the website from outside and alert on failures.