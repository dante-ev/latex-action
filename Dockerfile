FROM ghcr.io/dante-ev/texlive:2026-D

WORKDIR /root

COPY \
  entrypoint.sh \
  /root/

ENTRYPOINT ["/root/entrypoint.sh"]
