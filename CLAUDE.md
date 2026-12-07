# latex-action

GitHub Action that compiles LaTeX documents inside the
[`ghcr.io/dante-ev/texlive`](https://github.com/dante-ev/docker-texlive) image.
It is a thin wrapper: `action.yml` (inputs) + `Dockerfile` (FROM the texlive
image, copies `entrypoint.sh` and `report.rb`).

The `Dockerfile` also installs [ltx2any](https://github.com/reitzig/ltx2any)
(pinned commit), and texlogsieve from a pinned `main` commit, because `report.rb`
needs its unreleased `--json` option to turn the LaTeX log into annotations and
the job summary. Drop each install once docker-texlive ships it.

The default branch is **`edge`** (not `main`).

## Versioning

Mirrors [dante-ev/docker-texlive](https://github.com/dante-ev/docker-texlive):
**`YYYY-R`** (e.g. `2026-A`), one release per docker-texlive release it is based
on. Non-semver on purpose — see `CHANGELOG.md`.

## Base image & reproducibility

- **`edge` (default branch) uses `ghcr.io/dante-ev/texlive:edge`** so it tracks
  the latest docker-texlive build.
- **A tagged release pins** the base to the matching `:<year>-R`, e.g.
  `ghcr.io/dante-ev/texlive:2026-A`. That release can only be cut **after** the
  docker-texlive image of the same tag is published, since the build pulls it.

## Test locally

The entrypoint reads the inputs from `INPUT_<NAME>` environment variables, as
GitHub passes them to Docker actions. Locally, mount the workspace like GitHub
does and pass the inputs (`action.yml` defaults are not applied, so pass
`INPUT_COMPILER`/`INPUT_ARGS` or leave both empty to get the defaults):

```bash
docker build -t latex-action-test .
docker run --rm -v "$PWD":/github/workspace -w /github/workspace \
  -e HOME=/github/home -e GITHUB_WORKSPACE=/github/workspace \
  -e INPUT_ROOT_FILE=test.tex -e INPUT_WORKING_DIRECTORY=test/ \
  latex-action-test
# -> test/test.pdf (owned by root; test/.gitignore ignores the outputs)
```

## Cutting a release (e.g. `2026-A`)

1. `CHANGELOG.md`: add a `## [<year>-R] - <date>` section + compare link.
   `README.md`: under "Available versions", list the new tag as the latest
   release of its TeX Live year (replacing that year's previous tag).
2. `Dockerfile`: pin `FROM ghcr.io/dante-ev/texlive:<year>-R`.
3. Commit `Release <year>-R` and tag `<year>-R`.
4. Commit `Switch back to edge`.
5. Move the `latest` branch to the release tag; the README tells users to
   write `uses: dante-ev/latex-action@latest`:
   `git push --force origin <year>-R^{commit}:refs/heads/latest`

## CHANGELOG checks

`CHANGELOG.md` is validated in CI by `.github/workflows/check-changelog.yml`
([heylogs](https://github.com/nbbrd/heylogs)). `heylogs.properties` disables the
rules that clash with this changelog's custom layout. Run locally via
`jbang com.github.nbbrd.heylogs:heylogs-cli:0.18.1:bin check CHANGELOG.md`.

## Markdown checks

`.github/workflows/check-markdown.yml` runs markdownlint (rules in
`.markdownlint.yml`) on all Markdown files. Run locally:
`npx -y markdownlint-cli2 "**/*.md"`.
