#!/usr/bin/env bash
# Copyright 2016 The Fuchsia Authors. All rights reserved.
# Use of this source code is governed by a BSD-style license that can be
# found in the LICENSE file.

set -e

readonly SCRIPT_ROOT="$(cd $(dirname ${BASH_SOURCE[0]} ) && pwd)"

source "${SCRIPT_ROOT}/vars.sh"

# TODO(phosek): remove this after we finish migration to CIPD
rm -rf "${BUILDTOOLS_DIR}/linux64" "${BUILDTOOLS_DIR}/mac" "${BUILDTOOLS_DIR}/win"
#if [[ ! -d "${BUILDTOOLS_DIR}/${BUILDTOOLS_PLATFORM}/.cipd" ]]; then
  rm -rf "${BUILDTOOLS_DIR}/${BUILDTOOLS_PLATFORM}"
#fi

#${SCRIPT_ROOT}/cipd ensure -ensure-file "${SCRIPT_ROOT}/fuchsia.ensure" -root "${BUILDTOOLS_DIR}/${BUILDTOOLS_PLATFORM}" -log-level warning

pushd ${BUILDTOOLS_DIR} > /dev/null

date
base_url="http://www/components"
tarball="buildtools-linux-x64.tar.gz"
if [[ ! -f "${tarball}" ]]; then
  echo "Downloading ${tarball} ..."

  wget "${base_url}/${tarball}"
  wget "${base_url}/${tarball}.sha1sum"
  sha1sum -c ${tarball}.sha1sum
else
  echo "${tarball} already downloaded."
fi
date

echo "Extracting ${tarball} ..."
tar xf ${tarball}
echo -e "\nDone."
date

popd

# The modern host toolchains are fetched from CIPD rather than carried in the
# tarball: they are large and they are pinned in lockstep with the GN files
# named in modern.ensure.
#
# They get their own CIPD root.  `cipd ensure' owns its root exclusively -- it
# deletes anything there that its ensure file does not name -- so pointing it
# at ${BUILDTOOLS_PLATFORM} would wipe every tool the tarball just unpacked,
# leaving `gn: not found' as the only symptom.  Install into .modern instead
# and symlink the three subdirectories into place, which keeps the GN paths
# //buildtools/${host_platform}/{rust,clang,go}-modern working.
#
# This has to run after `tar xf` because the extraction directory is removed
# above.
echo "Fetching the modern host toolchains ..."
readonly MODERN_ROOT="${BUILDTOOLS_DIR}/.modern"
${SCRIPT_ROOT}/cipd ensure -ensure-file "${SCRIPT_ROOT}/modern.ensure" -root "${MODERN_ROOT}" -log-level warning
for subdir in rust-modern clang-modern go-modern; do
  ln -sfn "../.modern/${subdir}" "${BUILDTOOLS_DIR}/${BUILDTOOLS_PLATFORM}/${subdir}"
done

# GN comes from the same root, but it replaces the tarball's copy rather than
# sitting beside it: the tarball's gn predates GN's native Rust support and
# cannot parse the generated crate pool.  One meta-build tool for the tree.
ln -sfn "../.modern/gn-modern/gn" "${BUILDTOOLS_DIR}/${BUILDTOOLS_PLATFORM}/gn"
date

# The modern FIDL host tools -- fidlc, fidlgen_hlcpp and fidlgen_rust -- are
# built from an F6 checkout and have no CIPD package, so they ride in their own
# tarball alongside the buildtools one.
#
# They cannot go under .modern either: `cipd ensure' owns that root and deletes
# whatever modern.ensure does not name.  Extract at the top level and symlink
# into place instead, which keeps the GN path
# //buildtools/${host_platform}/fidl-modern working.
#
# An already-extracted fidl-modern is left alone and never re-downloaded, so a
# host that builds the three tools itself can drop them in and skip ${base_url}
# entirely.
readonly FIDL_MODERN_DIR="${BUILDTOOLS_DIR}/fidl-modern"
if [[ -d "${FIDL_MODERN_DIR}" ]]; then
  echo "fidl-modern already extracted."
else
  pushd ${BUILDTOOLS_DIR} > /dev/null
  fidl_tarball="fidl-modern-linux-x64.tar.gz"
  if [[ ! -f "${fidl_tarball}" ]]; then
    echo "Downloading ${fidl_tarball} ..."

    wget "${base_url}/${fidl_tarball}"
    wget "${base_url}/${fidl_tarball}.sha1sum"
    sha1sum -c ${fidl_tarball}.sha1sum
  else
    echo "${fidl_tarball} already downloaded."
  fi

  echo "Extracting ${fidl_tarball} ..."
  tar xf ${fidl_tarball}
  echo -e "\nDone."

  popd > /dev/null
fi
ln -sfn "../fidl-modern" "${BUILDTOOLS_DIR}/${BUILDTOOLS_PLATFORM}/fidl-modern"
date

###############################################################################
# From zircon/scripts/download-toolchain
###############################################################################
readonly OS="$(uname)"
readonly HOSTOS=$(uname | tr '[:upper:]' '[:lower:]')
readonly HOSTARCH="$(uname -m)"
readonly INSTALL_DIR="${BUILDTOOLS_DIR}/${BUILDTOOLS_PLATFORM}"
# Use relative path so it wont' break when FUCHSIA_ROOT changes.
readonly PREBUILT_DIR="../../zircon/prebuilt/downloads"

rm -rf ${INSTALL_DIR}/clang
rm -rf ${INSTALL_DIR}/clang.stamp
ln -s ${PREBUILT_DIR}/clang ${INSTALL_DIR}/clang
ln -s ${PREBUILT_DIR}/clang.stamp ${INSTALL_DIR}/clang.stamp
