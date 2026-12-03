# Nginx ModSecurity Packages

Prebuilt Debian/Ubuntu (amd64) Nginx packages with ModSecurity v3 and the Core Rule Set (CRS).

> **Note**
> This is a third-party repository and is not officially maintained by the
> ModSecurity project. Please report packaging problems in
> [this repository's issues](https://github.com/milad-zanganeh/modsecurity-packages/issues).

## Bundled component versions

Builds are pinned (see the variables at the top of `build.sh`):

| Component | Version |
|-----------|---------|
| libmodsecurity | v3.0.17 |
| ModSecurity-nginx connector | v1.0.4 |
| OWASP CRS | v4.31.0 |

Each release also ships a `VERSIONS.txt` and `SHA256SUMS` with the exact
versions and checksums of the built packages. Nginx is built from the
nginx.org source package matching the release tag.

## Supported distributions

Architecture: amd64 only.

- Ubuntu 22.04 (Jammy)
- Ubuntu 24.04 (Noble)
- Debian 12 (Bookworm)
- Debian 13 (Trixie)

## Install from Cloudsmith repository (recommended)

We publish packages to a Cloudsmith apt repository, signed with its GPG key.
The quick setup below pipes a script into a root shell; if you prefer to
inspect what runs, download `setup.deb.sh` first or use the manual setup. This lets you install and update via your system package manager.

### Quick setup (auto-detect)

```bash
curl -1sLf \
  'https://dl.cloudsmith.io/public/nginx/modsecurity/setup.deb.sh' \
  | sudo -E bash
```

### Force specific distro/codename/arch/component (optional)

```bash
curl -1sLf \
  'https://dl.cloudsmith.io/public/nginx/modsecurity/setup.deb.sh' \
  | sudo -E distro=DISTRO codename=CODENAME arch=ARCH component=COMPONENT bash
```

### Manual setup (alternative)

```bash
apt-get install -y debian-keyring  # debian only
apt-get install -y debian-archive-keyring  # debian only
apt-get install -y apt-transport-https

# For Debian Stretch, Ubuntu 22.04 and later
keyring_location=/usr/share/keyrings/nginx-modsecurity-archive-keyring.gpg
# For Debian Jessie, Ubuntu 15.10 and earlier
keyring_location=/etc/apt/trusted.gpg.d/nginx-modsecurity.gpg

curl -1sLf 'https://dl.cloudsmith.io/public/nginx/modsecurity/gpg.96896FFB30D18241.key' | gpg --dearmor >> ${keyring_location}
curl -1sLf 'https://dl.cloudsmith.io/public/nginx/modsecurity/config.deb.txt?distro=ubuntu&codename=xenial&component=main' > /etc/apt/sources.list.d/nginx-modsecurity.list
sudo chmod 644 ${keyring_location}
sudo chmod 644 /etc/apt/sources.list.d/nginx-modsecurity.list
apt-get update
```

Note: Replace `ubuntu`, `xenial` and `main` above with your actual distribution, codename and component.

## Install deb package directly

On the target machine download the latest version of deb file. see [Releases](https://github.com/milad-zanganeh/modsecurity-packages/releases)

## Verify checksums

Packages are not GPG-signed when downloaded directly; verify them against the
`SHA256SUMS` file attached to the same release:

```bash
sha256sum -c --ignore-missing SHA256SUMS
```

Packages from the Cloudsmith repository are signed with the repository GPG key
(`96896FFB30D18241`, see manual setup above).

Install it using cli:

```bash
sudo dpkg -i ./nginx_*.deb && sudo apt install -f 
```


## Enable ModSecurity in Nginx

Add a server block similar to this and reload Nginx:

```nginx
server {
    ...
    modsecurity on;
    modsecurity_rules_file /etc/nginx/modsec/main.conf;
    ...

    location / {
        ...
    }
}
```
