# Customer reply: Capstone 3

**Ticket:** Software updates and installs on the server are failing
**Related incident:** `incidents/12-capstone3.md`

---

**Subject: Resolved: software updates work on your server again**

Hi,

Thank you for reporting this. I understand it is frustrating when updates and installs stop working. There were two separate problems, and both are fixed.

**What I found**

1. The server could not look up names. A name lookup works like a phone book: before the server can contact "security.ubuntu.com", it has to find its number. The server was set to use a lookup service that does not answer, so every lookup timed out and the update tool could not find the Ubuntu update servers. The internet connection itself was working. I confirmed that by reaching an internet address directly, and by asking a different lookup service, which answered at once.
2. The server's storage was almost full. Only about 30 MB of 6.7 GB was free, and the updates need about 51 MB to download. The update tool checked first and stopped, so nothing was left half-installed.

**What I did**

- I removed the manual lookup setting, so the server uses the one your cloud network provides.
- I freed up the storage by removing the large file that was using most of it.

**How I checked it works**

- The update tool reaches all four Ubuntu update sources without errors.
- A full upgrade of 15 packages completes, and nothing needs a restart.
- Storage is back to 54% used, with 3.1 GB free.
- Your website responds normally.

**What I do not know**

I cannot tell how the lookup setting was changed or what created the large file. If you or your team changed network settings, or ran an export, a backup or a large download on this server, please tell me when and I can help stop it happening again.

**What I recommend**

- Set up an alert when storage use reaches about 80%, and make sure log files are rotated.
- Add a simple check that tests whether the server can look up a name, so you are alerted when it stops working.
- Avoid changing the server's network settings by hand, and test a software update after any network or storage change.

If you notice anything else, reply to this message.

Kind regards,
Sejal Thakur