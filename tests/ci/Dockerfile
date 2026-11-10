# The Linux image tests/pr-checks.sh runs the suite in: the tools CI's ubuntu-latest job
# used (bash, git, jq, Python with pytest, shellcheck), on the same Ubuntu release. Not
# root, like the GitHub runner: a few tests check that an unreadable file is reported, and
# root can read anything.
FROM ubuntu:24.04
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      bash ca-certificates git jq python3 python3-pytest shellcheck \
 && rm -rf /var/lib/apt/lists/* \
 && useradd -m runner
USER runner
RUN git config --global user.name runner \
 && git config --global user.email runner@localhost \
 && git config --global --add safe.directory '*' \
 && git config --global init.defaultBranch main
WORKDIR /home/runner
