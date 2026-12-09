#!/bin/bash
set -e 
export DEBIAN_FRONTEND=noninteractive
CI_PROJECT_DIR=$PWD

# Pinned component versions (override via environment to bump)
MODSECURITY_VERSION="${MODSECURITY_VERSION:-v3.0.17}"
MODSECURITY_NGINX_VERSION="${MODSECURITY_NGINX_VERSION:-v1.0.4}"
CRS_VERSION="${CRS_VERSION:-v4.31.0}"
NGINX_VERSION_REQ=$(echo "$TAG_NAME" | sed -E 's/^nginx-//; s/^[vV]//')


apt update && apt install -y \
    curl \
    gnupg2 \
    ca-certificates \
    lsb-release \
    pkg-config \
    wget

DISTRO=$(lsb_release -is | tr '[:upper:]' '[:lower:]')
RELEASE=$(lsb_release -cs)


curl https://nginx.org/keys/nginx_signing.key | gpg --dearmor -o /usr/share/keyrings/nginx-archive-keyring.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/nginx-archive-keyring.gpg] http://nginx.org/packages/$DISTRO $RELEASE nginx" \
    | tee /etc/apt/sources.list.d/nginx.list \
    && echo "deb-src [signed-by=/usr/share/keyrings/nginx-archive-keyring.gpg] http://nginx.org/packages/$DISTRO $RELEASE nginx" \
    >> /etc/apt/sources.list.d/nginx.list 

/bin/bash -c 'echo -e "Package: *\nPin: origin nginx.org\nPin: release o=nginx\nPin-Priority: 900\n"  | tee /etc/apt/preferences.d/99nginx' && apt update

SRC_VER=$(apt-cache showsrc nginx | awk '/^Version:/ {print $2}' | grep -E "^${NGINX_VERSION_REQ}([~+:-]|$)" | head -n1 || true)
echo "SRC_VER: $SRC_VER"

if [ -z "$SRC_VER" ]; then
    echo "ERROR: Requested NGINX version '$NGINX_VERSION_REQ' not found for $DISTRO $RELEASE in nginx.org repository."
    exit 1
fi


apt install -y \
    build-essential \
    dpkg-dev \
    devscripts \
    debhelper \
    libpcre2-dev \
    fakeroot \
    zlib1g-dev \
    libssl-dev \
    git \
    libyajl-dev \
    autoconf \
    automake \
    libtool \
    libcurl4-openssl-dev \
    libxml2-dev \
    libgeoip-dev \
    libpcre2-dev \
    quilt


rm -rf /nginx && mkdir -p /nginx && apt update && (cd /nginx && apt source nginx=$NGINX_VERSION_REQ && mv  $(ls -d /nginx/nginx-*) /nginx/nginx-latest)
cp $CI_PROJECT_DIR/rules /nginx/nginx-latest/debian/rules
rm -rf ModSecurity
git clone --depth 1 -b "$MODSECURITY_VERSION" https://github.com/owasp-modsecurity/ModSecurity.git
(cd ModSecurity \
    && git submodule update --init --recursive \
    && ./build.sh \
    && ./configure --with-yajl --with-pcre2=/usr \
    && make -j$(nproc) \
    && make install \
    && mkdir -p /usr/local/modsecurity/etc \
    && cp modsecurity.conf-recommended /usr/local/modsecurity/etc/modsecurity.conf \
    && wget -O /usr/local/modsecurity/etc/unicode.mapping "https://raw.githubusercontent.com/owasp-modsecurity/ModSecurity/$MODSECURITY_VERSION/unicode.mapping")

git clone --depth 1 -b "$MODSECURITY_NGINX_VERSION" https://github.com/owasp-modsecurity/ModSecurity-nginx.git && mv ModSecurity-nginx /usr/src/modsecurity

git clone --depth 1 -b "$CRS_VERSION" https://github.com/coreruleset/coreruleset.git /etc/nginx/modsec && rm -rf /etc/nginx/modsec/.git

cp $CI_PROJECT_DIR/modsec/main.conf /etc/nginx/modsec/main.conf

echo "libmodsecurity install check:"
ls -la /usr/local/modsecurity/lib /usr/local/modsecurity/include/modsecurity/modsecurity.h
ldd /usr/local/modsecurity/lib/libmodsecurity.so | grep -i "not found" && { echo "ERROR: libmodsecurity has unresolved dependencies"; exit 1; } || true

(cd /nginx/nginx-latest && dpkg-buildpackage -b -us -uc) || {
    echo "=== nginx configure failed; compiler output from objs/autoconf.err ==="
    cat /nginx/nginx-latest/objs/autoconf.err 2>/dev/null || true
    find /nginx/nginx-latest -name autoconf.err -exec cat {} \; 2>/dev/null | tail -60
    exit 1
}

mkdir -p $CI_PROJECT_DIR/out
cp /nginx/nginx_*.deb $CI_PROJECT_DIR/out/ || { echo "No non-dbg .deb found"; exit 1; }

(cd $CI_PROJECT_DIR/out && sha256sum *.deb | tee SHA256SUMS)
cat > $CI_PROJECT_DIR/out/VERSIONS.txt <<VEOF
nginx: $NGINX_VERSION_REQ
libmodsecurity: $MODSECURITY_VERSION
ModSecurity-nginx: $MODSECURITY_NGINX_VERSION
coreruleset: $CRS_VERSION
VEOF

echo "Setup CLOUD_CLI"
apt update && apt install python3 python3-venv -y  &&   python3 -m venv . && . bin/activate && pip3 install cloudsmith-cli

cloudsmith push deb "nginx/modsecurity/$DISTRO/$RELEASE" "$(ls $CI_PROJECT_DIR/out/*.deb)" || echo "WARNING: Cloudsmith push failed (non-fatal)."
