#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

[[ $# == 3 ]] || { echo "Usage: $0 VERSION UBUNTU_VERSION OUTPUT_DIR" >&2; exit 2; }
version=$1
ubuntu=$2
output=$3
[[ $ubuntu == 24.04 || $ubuntu == 26.04 ]]
case "$version" in
    0~vdm-baseline | 0~vdm-next) ;;
    *)
        [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
        [[ $version == "$(sed -nE "s/^(_VERSION|PROGRAM_VERSION|VERSION)=['\"]([0-9]+\.[0-9]+\.[0-9]+)['\"]$/\2/p" src/octosail)" ]] || {
            echo 'The package version must match the application version.' >&2
            exit 2
        }
        ;;
esac

export SOURCE_DATE_EPOCH
SOURCE_DATE_EPOCH=$(git log -1 --format=%ct)
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
chmod 0755 "$stage"
install -d "$stage/DEBIAN" "$stage/usr/bin" "$stage/usr/share/doc/octosail"
install -m 0644 LICENSE "$stage/usr/share/doc/octosail/copyright"
make install PREFIX=/usr DESTDIR="$stage"

dependencies='bash, ca-certificates, curl, openssh-client, jq'
if [[ $ubuntu == 26.04 ]]; then
    dependencies+=', awscli (>= 2)'
fi

cat >"$stage/DEBIAN/control" <<EOF
Package: octosail
Version: $version
Architecture: amd64
Maintainer: OctoLeo <5607939+Llewellynvdm@users.noreply.github.com>
Section: utils
Priority: optional
Depends: $dependencies
Homepage: https://github.com/octoleo/octosail
Description: Manage Amazon Lightsail instances from the command line
EOF

mkdir -p -- "$output"
name="octosail_${version}_ubuntu${ubuntu}_amd64.deb"
dpkg-deb --root-owner-group -Zgzip --build "$stage" "$output/$name"
(cd -- "$output" && sha256sum -- "$name" >"SHA256SUMS-ubuntu$ubuntu")
