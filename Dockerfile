FROM ghcr.io/dante-ev/texlive:edge

# ltx2any is not part of TeX Live; install it here until docker-texlive ships it.
ARG LTX2ANY_COMMIT=5996f6e0997d3b8029703840d0d35462b0632251
RUN apt-get update -qq && \
    DEBIAN_FRONTEND=noninteractive apt-get install -qqy --no-install-recommends ruby-dev && \
    git clone -q https://github.com/reitzig/ltx2any.git /opt/ltx2any && \
    git -C /opt/ltx2any checkout -q "$LTX2ANY_COMMIT" && \
    cd /opt/ltx2any && \
    BUNDLE_SILENCE_ROOT_WARNING=1 bundle install --quiet && \
    ln -s /opt/ltx2any/ltx2any /usr/local/bin/ltx2any && \
    rm -rf /var/lib/apt/lists/*

# texlogsieve --json (annotations) is not released yet; drop this once TeX Live ships it.
ADD --chmod=755 https://gitlab.com/lago/texlogsieve/-/raw/df2a01a89d8c97670c2cdd7d86934b946f2e488e/texlogsieve /opt/texlogsieve/texlogsieve

WORKDIR /root

COPY \
  entrypoint.sh \
  report.rb \
  /root/

ENTRYPOINT ["/root/entrypoint.sh"]
