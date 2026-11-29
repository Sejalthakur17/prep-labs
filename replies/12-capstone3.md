# Customer reply: Capstone 3

**Ticket:** Software updates and installs on the server are failing
**Related incident:** `incidents/12-capstone3.md`

---

**Subject:** Resolved: software updates work on your server again

Hi,

Thank you for reporting this. I understand it is frustrating when updates and installs stop working. There were two separate problems, and both are fixed.

**What I found**

1. *The server could not look up names.* A name lookup works like a phone book: before the server can contact "security.ubuntu.com", it has to find the number for it. The server was set to use a lookup service at one address (192.0.2.1) that does not answer, so every lookup timed out and the update tool could not find the Ubuntu update servers. The server's internet connection itself was working. I confirmed this by reaching an internet address directly, and by asking a different lookup service, which answered immediately.

2. *The server's storage was almost full.* Only about 30 MB of 6.7 GB was free. The pending updates need about 51 MB to download, so the update tool stopped before it started. It checks first, so nothing was left half-installed.

**What I did**
- I removed the manual lookup setting, so the server uses the lookup service your cloud network provides (172.31.0.2).
- I freed storage space by removing a large file that was using most of the free space.

**How I checked it works**
- The update tool contacts all four Ubuntu update sources without errors.
- A full upgrade of 15 packages now completes. Afterwards the server reports that the running kernel is up to date and no services need to be restarted.

**What I do not know**
I cannot tell how the lookup setting was changed, or what created the large file. If you or your team changed network settings, or ran an export, a backup or a large download on this server, please tell me when, and I can help stop it from happening again. I will also confirm the remaining free space and that your website still responds, and write to you with the result.

**What I recommend**
- Set up an alert when storage use reaches about 80%, and make sure log files are rotated.
- Add a simple check that tests whether the server can look up a name, so you are alerted when it stops working.
- Avoid changing the server's network settings by hand. Let the cloud network provide them.
- After any network or storage change, test a software update straight away.

If you notice anything else in the meantime, reply to this message.

Kind regards,
Sejal Thakur
