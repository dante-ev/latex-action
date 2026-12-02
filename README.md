# latex-action [![GitHub Actions Status](https://github.com/dante-ev/latex-action/workflows/Test%20Github%20Action/badge.svg)](https://github.com/dante-ev/latex-action/actions)

🚧 For a more lightweight solution, head to <https://github.com/zauguin/install-texlive> 🚧

GitHub Action to compile LaTeX documents. This actions runs on docker using a [maximal TeXLive environment](https://hub.docker.com/r/danteev/texlive/) installed.

## Inputs

* `root_file`

    The root LaTeX file(s) to be compiled. This input is required.
    Multiple files are given one per line.
    Glob patterns are supported, including `**` and extended globs such as `!(draft)*.tex`.

    ```yaml
    with:
      root_file: |
        file1.tex
        chapters/*.tex
    ```

* `working_directory`

    The working directory for the latex compiler to be invoked.
    It is created if it does not exist.

* `work_in_root_file_dir`

    Change to each root file's directory before compiling it.
    Useful when each document has its own directory. Defaults to `false`.

* `continue_on_error`

    Continue building the remaining documents if one fails.
    The action still reports a failure at the end. Defaults to `false`.

* `compiler`

    The LaTeX engine to be used. By default [`latexmk`](https://ctan.org/pkg/latexmk) is used. `latexmk` automates the process of generating LaTeX documents by issuing the appropriate sequence of commands to be run.

* `args`

    The extra arguments to be passed to the compiler. By default, it is `-pdf -file-line-error -halt-on-error -interaction=nonstopmode`. This tells `latexmk` to use `pdflatex`. Refer to [`latexmk` document](http://texdoc.net/texmf-dist/doc/support/latexmk/latexmk.pdf) for more information.

* `extra_system_packages`

    The extra packages to be installed by [`apt-get`](https://en.wikipedia.org/wiki/APT_(Package_Manager)) separated by space.

* `extra_fonts`

    Extra font files (`.ttf`/`.otf`) to install, e.g., for `fontspec`.
    One per line; glob patterns are supported.

    ```yaml
    with:
      extra_fonts: |
        ./fonts/custom.ttf
        ./fonts/*.otf
    ```

* `extra_font_packages`

    Deprecated, use `extra_fonts`.
    Fonts packaged as ZIP file (`fonts` means `fonts.zip`).

* `pre_compile`

    Bash commands to execute before compilation, e.g., `tlmgr update --self && tlmgr update --all`.

* `post_compile`

    Bash commands to execute after compilation, e.g., `latexmk -c`.

* `latexmk_shell_escape`, `latexmk_use_lualatex`, `latexmk_use_xelatex`

    Enable shell-escape, use LuaLaTeX, or use XeLaTeX with `latexmk`.
    Only valid with the default `compiler: latexmk`. Default to `false`.

## Annotations and job summary

After each document, the action reads the LaTeX log and reports its errors and warnings as [annotations](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-commands#setting-a-warning-message) at the offending file and line, also for files included with `\input` or `\include`.
On pull requests, they appear inline in the "Files changed" tab.
The job summary lists them per root file.
The log is expected next to the root file's job name (e.g., `main.log` for `main.tex`); with `-outdir` or `-jobname` in `args`, no annotations are created.

## Examples

### Build `main.tex` using `latexmk`

Note that by default [`latexmk`](https://ctan.org/pkg/latexmk) is used.
`latexmk` automates the process of generating LaTeX documents by issuing the appropriate sequence of commands to be run.

```yaml
name: Build LaTeX document
on: [push]
jobs:
  build_latex:
    runs-on: ubuntu-latest
    steps:
      - name: Set up Git repository
        uses: actions/checkout@v2
      - name: Compile LaTeX document
        uses: dante-ev/latex-action@latest
        with:
          root_file: main.tex
```

### Build `example-class-relations--svg.tex` using `lualatex`

This is required if one does not trust latexmk and wants to build "by hand"

```yaml
name: Build LaTeX document
on: [push]
jobs:
  build_latex:
    runs-on: ubuntu-latest
    steps:
      - name: Set up Git repository
        uses: actions/checkout@v2
      - name: example-class-relations--svg
        uses: dante-ev/latex-action@latest
        with:
          root_file: example-class-relations--svg.tex
          compiler: lualatex
          args: -interaction=nonstopmode -shell-escape
```

### "Real" document

In a "real" document, one would have to encode all steps one after another:

```yaml
name: Build LaTeX document
on: [push]
jobs:
  build_latex:
    runs-on: ubuntu-latest
    steps:
      - name: Set up Git repository
        uses: actions/checkout@v2
      - name: pdflatex main
        uses: dante-ev/latex-action@latest
        with:
          root_file: main.tex
          compiler: pdflatex
          args: -interaction=nonstopmode -shell-escape
      - name: bibtex main
        uses: dante-ev/latex-action@latest
        with:
          root_file: main.aux
          compiler: bibtex
          args: 
      - name: pdflatex main
        uses: dante-ev/latex-action@latest
        with:
          root_file: main.tex
          compiler: pdflatex
          args: -interaction=nonstopmode -shell-escape
```

### Build using `ltx2any`

[ltx2any](https://github.com/reitzig/ltx2any) runs the necessary tools itself and renders a readable digest of the log, which is added to the job summary.
Set `args` to an empty string, as the default arguments are meant for `latexmk`:

```yaml
      - name: Compile LaTeX document
        uses: dante-ev/latex-action@latest
        with:
          root_file: main.tex
          compiler: ltx2any
          args: ""
```

ltx2any options (e.g., `-e lualatex`) go into `args`.

### Custom build script

When using a custom executable shell script for building, set `compiler` to the script path. The script receives `root_file` as its argument; set `args` to an empty string to avoid passing the default `latexmk` flags:

```yaml
name: Build LaTeX document
on: [push]
jobs:
  build_latex:
    runs-on: ubuntu-latest
    steps:
      - name: Set up Git repository
        uses: actions/checkout@v2
      - name: release.sh
        uses: dante-ev/latex-action@latest
        with:
          root_file: main.tex
          compiler: ./release.sh
          args: ""
```

Real life example: <https://github.com/koppor/plantuml/blob/main/.github/workflows/build-and-publish.yml>

## FAQs

### How to use XeLaTeX or LuaLaTeX instead of pdfLaTeX?

By default, this action uses pdfLaTeX. If you want to use XeLaTeX or LuaLaTeX, set `latexmk_use_xelatex: true` or `latexmk_use_lualatex: true` respectively. Alternatively, you could create a `.latexmkrc` file. Refer to the [`latexmk` document](https://mg.readthedocs.io/latexmk.html) for more information.
Please mind that it is **not recommend** to change the `compiler` parameter, as the by default used `latexmk` has the advantage of determinating the (re)compilation steps automatically and executes them.

### How to enable `--shell-escape`?

Set `latexmk_shell_escape: true`.
When not using `latexmk`, add `-shell-escape` to `args`.

### How to add additional paths to the LaTeX input search path?

If you have custom package (`.sty`) or class (`.cls`) files in other directories, add them to the `TEXINPUTS` environment variable:

```yaml
- uses: dante-ev/latex-action@latest
  with:
    root_file: main.tex
  env:
    TEXINPUTS: ".:./custom_template//:"
```

Use paths relative to the working directory.
Do not use `${{ github.workspace }}`: the action runs in a Docker container, where the workspace is mounted at a different path.
More information on `TEXINPUTS` is available [at TeX.SX](https://tex.stackexchange.com/a/93733).

### The build fails, how to solve it?

1. Check the GitHub Actions log for the error message.
2. Build the document locally with the same TeX Live version, e.g., using the [docker image](https://github.com/dante-ev/docker-texlive).
3. Narrow the problem down to a [minimal working example](https://tex.meta.stackexchange.com/q/228).
4. [Open an issue](https://github.com/dante-ev/latex-action/issues/new) with that example.

### Where does the initial code come from?

The initial code is from [xu-cheng/latex-action](https://github.com/xu-cheng/latex-action).
The idea there is to initially provide all packages instead of using [texliveonfly](https://ctan.org/pkg/texliveonfly).
Using a full installation, this action also offers to use packages such as [pax](https://ctan.org/pkg/pax), which require other tooling such as perl.
More reasoning is given in [ADR-0002](https://github.com/dante-ev/docker-texlive/blob/master/docs/adr/0002-provide-all-packages.md#provide-all-packages).

### How can I speedup the build?

You can try to use [caching](https://docs.github.com/en/actions/guides/caching-dependencies-to-speed-up-workflows), though be careful as sometimes a LaTeX document needs to be rebuilt completly in order to have a proper result.

Here is an example that rebuilds uses the cache at most once a day. The files to cache [are taken from the well-known GitHub `.gitignore` templates](https://github.com/github/gitignore/blob/master/TeX.gitignore):

```yaml
      # https://github.com/actions/cache#creating-a-cache-key
      # http://man7.org/linux/man-pages/man1/date.1.html
      - name: Get Date
        id: get-date
        run: |
          echo "::set-output name=date::$(/bin/date -u "+%Y%m%d")"
        shell: bash

      - name: Cache
        uses: actions/cache@v2.1.3
        with:
          # A list of files, directories, and wildcard patterns to cache and restore
          path: |
            *.aux
            *.lof
            *.lot
            *.fls
            *.out
            *.toc
            *.fmt
            *.fot
            *.cb
            *.cb2
            .*.lb
            *.bbl
            *.bcf
            *.blg
            *-blx.aux
            *-blx.bib
            *.run.xml
          key: ${{ runner.os }}-${{ steps.get-date.outputs.date }}
```

## Where to find my PDF?

The PDF is placed next to the LaTeX source file.
Use an appropriate GitHub action to make it available:

* [upload-artifact](https://github.com/actions/upload-artifact) stores it as artifact of the workflow run:

  ```yaml
  - uses: actions/upload-artifact@v4
    with:
      name: PDF
      path: main.pdf
  ```

* [action-gh-release](https://github.com/softprops/action-gh-release) attaches it to a GitHub release.
* `rsync` via [action-rsyncer](https://github.com/Pendect/action-rsyncer), `scp`, or a push to the `gh-pages` branch deploys it elsewhere.

## Available versions

* `@latest` points to the latest release of [DANTE e.V.'s docker-texlive](https://github.com/dante-ev/docker-texlive)
* `@edge` is the latest development version of [DANTE e.V.'s docker-texlive](https://github.com/dante-ev/docker-texlive)

To stay on a TeX Live year, use the latest release of that year.
Each is based on the docker-texlive release with the same tag.

* `@2026-D` - latest TeX Live 2026 release
* `@2025-A` - latest TeX Live 2025 release
* `@2024-B` - latest TeX Live 2024 release
* `@2023-A` - latest TeX Live 2023 release
* `@2021-C` - latest TeX Live 2021 release
* `@2020-A` - latest TeX Live 2020 release
* `@2019-A` - latest TeX Live 2019 release
* For all other versions see [CHANGELOG.md](CHANGELOG.md).

## License

MIT
