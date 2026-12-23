---
---

# README

## usage

### allocate disk capacity for notes

```shell
docker volume create rx-bandits-notes-store
```

#### ext4

The `ext4` filesystem does not natively support filesystem quotas. Instead,
we can setup a loopback filesystem that is capped at `1G`, or however the
maximum capacity you wish to allocate to this service.

```shell
sudo mkdir -p /srv/docker-disks /mnt/docker/rx-bandits-notes
sudo truncate -s 1G /srv/docker-disks/rx-bandits-notes.img
sudo mkfs.ext4 /srv/docker-disks/rx-bandits-notes.img
```

Append to `/etc/fstab`:

```shell
# 1G quota for rx-bandits-notes-1 docker volume
/srv/docker-disks/rx-bandits-notes.img  /mnt/docker/rx-bandits-notes  ext4  loop,defaults  0 0
```

Verify `/etc/fstab`:

```shell
sudo systemctl daemon-reload
sudo findmnt --verify
```

If successful, then you may mount with `sudo mount -a`. Finally, you can 
create the docker volume:


```shell
docker volume create --driver local \
  --opt type=none \
  --opt device=/mnt/docker/rx-bandits-notes \
  --opt o=bind \
rx-bandits-notes-store
```

### setup HTTP authentication

Note the *space* at the beginning of the shell command. The *space* character
keeps the command from entering your shell history and the `\` character
ensures that no *shell alias* can override the command.

```shell
 \htpasswd -b ./htpasswd user1 password1
```

### list

```shell
curl -u user1:password1 -X PROPFIND -H "Depth: 1" "http://localhost:8089"
```

### upload

```shell
curl -u user1:password1 -T ./file.txt "http://localhost:8089"
```

### download

```shell
curl -u user1:password1 -O "http://localhost:8089"
```

### create dir

```shell
curl -u user1:password1 -X MKCOL "http://localhost:8089"
```

### rename or move

```shell
curl -u user1:password1 -X MOVE -H "Destination: http://localhost:8089" \
    "http://localhost:8089/file.md"
```

### copy file

```shell
curl -u user1:password1 -X COPY -H "Destination: https://localhost:8089" \
    "http://localhost:8089/file.md"
```

### delete 

```shell
curl -u user1:password1 -X DELETE "https://rx-bandits-notes.479831.xyz/file.md"
```

## templates

- `scripts/package-obsidian-template.sh`
- `scripts/package-obsidian-template.ps1`


**IMPORTANT(JEFF)**: If your master vault uses other third-party plugins 
that store API keys or tokens in their own `plugins/<plugin-name>/data.json` 
(for example, AI assistants, Readwise, or Git plugins), add 
`--exclude='plugins/<plugin-name>/data.json'` (Linux) or a 
`Remove-Item` line (Windows) to the staging block so those keys are never 
bundled into the zip.

### linux

```shell
chmod +x package-obsidian-template.sh
# Build local zip only:
./package-obsidian-template.sh ~/Documents/MasterVault ./obsidian-template.zip

# Build and upload directly to WebDAV:
./package-obsidian-template.sh ~/Documents/MasterVault ./obsidian-template.zip https://rx-bandits-notes.479831.xyz jeff
```

### windows

```shell
# Build local zip only:
.\Package-ObsidianTemplate.ps1 -VaultDir "$HOME\Documents\MasterVault" -OutputZip ".\obsidian-template.zip"

# Build and upload directly to WebDAV:
.\Package-ObsidianTemplate.ps1 -VaultDir "$HOME\Documents\MasterVault" -OutputZip ".\obsidian-template.zip" -UploadUrl "https://rx-bandits-notes.479831.xyz" -Username "jeff"
```

## bootstrap

Bootstrap a new team member's `.obsidian` folder from a shared template 
directory while stripping out volatile workspace files and existing 
credentials.

- `scripts/bootstrap-obsidian.sh`
- `scripts/Bootstrap-Obsidian.ps1`

Zip your sanitized `.obsidian` folder so that the contents (e.g., `app.json`, 
`plugins/`, `themes/`) sit at the root of the archive (or inside a single 
`.obsidian/` folder—both scripts handle either layout) and upload 
`obsidian-template.zip` to your WebDAV server.

**First-time Obsidian security prompt**: When a new team member opens the 
bootstrapped vault for the first time, Obsidian will prompt them to **Turn on 
community plugins** (for security, Obsidian disables *community plugins* on 
newly opened vaults until confirmed once).

### linux

```shell
chmod +x bootstrap-obsidian.sh
# With WebDAV Basic Auth (prompts securely for password):
./bootstrap-obsidian.sh https://rx-bandits-notes.479831.xyz ~/Documents/TeamVault jeff
```

### windows

```shell
# With WebDAV Basic Auth (prompts securely for password):
.\Bootstrap-Obsidian.ps1 -ZipUrl "https://rx-bandits-notes.479831.xyz" -VaultDir "$HOME\Documents\TeamVault" -Username "jeff"
```

### fail2ban

```shell
# status of all active jails
sudo fail2ban-client status
# status of one jail
sudo fail2ban-client status nginx-webdav-auth
# lift the IP ban on all jails
sudo fail2ban-client unbanip x.x.x.x
# ban an IP on all jails
sudo fail2ban-client banip x.x.x.x
# ban an IP on one jail
sudo fail2ban-client set nginx-webdav-auth banip x.x.x.x
# unban an IP on one jail
sudo fail2ban-client set nginx-webdav-auth unbanip x.x.x.x
# Prevent future bans: Add the IP/CIDR to ignoreip
# in a drop-in file under /etc/fail2ban/jail.d/
# (e.g., ignoreip = 127.0.0.1/8 203.0.113.10) and run
sudo fail2ban-client reload
```

```shell
sudo nft list ruleset
sudo iptables -L DOCKER-USER
```

