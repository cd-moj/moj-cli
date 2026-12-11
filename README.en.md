# moj — the MOJ problem-authoring CLI

[Versão em português: `README.md`](README.md)

This document follows **STE** (Simplified Technical English): one instruction per sentence, short
sentences, active voice, one term per concept. The glossary is at the end.

`moj` creates and edits MOJ problems. You do not need git. You do not need an SSH key. You need
only your MOJ login. There are two ways of working. Both give access to everything the web page has.

- **Interactive editor**. Run `moj edit <id|dir>`. The menu shows the same fields as the page.
- **Local files**. Run `moj clone <id>`. Edit the files with your editor. Run `moj push`.
- **Changed on the web?** Run `moj pull` inside the folder. `pull` brings the server changes into the folder.

Inside the folder of a problem, the `<id>` is optional. See [Implicit id and team work](#implicit-id-and-team-work).

## Installation

Requirements: `bash`, `curl` and `jq`. For `moj edit`, set the `$EDITOR` variable.

1. Download the file.
2. Make the file executable.
3. Put the file in your `PATH`.

```bash
curl -fsSL https://moj.naquadah.com.br/moj -o ~/.local/bin/moj && chmod +x ~/.local/bin/moj
```

After the installation, use these three commands to keep the CLI up to date:

- `moj update` updates the CLI itself. It downloads the served artifacts and replaces the file in place.
- `moj version` compares your build with the server build.
- `moj doctor` diagnoses the environment: update status, `jq`, `curl`, mojtools, bwrap and session.
  Start with it when something looks wrong.

The CLI warns you when it is out of date. The server sends the `X-Moj-Cli-Status` header in every
response. If your build is behind, the CLI prints a warning to stderr once a day. The command
continues normally. A CLI from before September 2026 has no marker in the User-Agent. That CLI gets
the same hint appended to the server error messages.

The CLI has four layers. Each layer is one executable. Download only what you use.

| Executable | Who uses it | How to download |
|---|---|---|
| `moj` | problem author | command above |
| `moj-contest` | contest organizer (`moj contest …` delegates here) | `curl -fsSL https://moj.naquadah.com.br/moj-contest -o ~/.local/bin/moj-contest && chmod +x ~/.local/bin/moj-contest` |
| `moj-comp` | competitor or student (`moj comp …` delegates here). It is the only layer with the **offline mode** | `curl -fsSL https://moj.naquadah.com.br/moj-comp -o ~/.local/bin/moj-comp && chmod +x ~/.local/bin/moj-comp` |
| `moj-judges` | admin of the judge fleet (`moj judges …` delegates here): `ls`/`show` show slots, CPUs per slot, slots per NUMA node, SMT and the `hold` (a judge held for a wide job); `config <host> --parallel-max N`; `parallel off\|auto [--cushion F] [--share F]` = global policy of parallel tests (in contests: `off`). A training admin reads; only the super-admin changes | `curl -fsSL https://moj.naquadah.com.br/moj-judges -o ~/.local/bin/moj-judges && chmod +x ~/.local/bin/moj-judges` |

The served files are self-contained. The script `mkdist.sh` builds each one from `lib/core.sh` and
the layer. When you run from the repository, each script loads `lib/core.sh` directly.

### Configuration (optional)

| Variable | Effect |
|---|---|
| `MOJ_URL` | server address. Default: `https://moj.naquadah.com.br` |
| `EDITOR` | text editor for `moj edit` |
| `MOJ_CONFIG_DIR` | folder of the token and the cache |
| `MOJ_CONTEST` | the target contest. It works as `-c` in `moj-contest` and `moj-comp`; `moj` ignores it (authoring always runs in the treino) |
| `MOJ_HOST` | `Host` header. Use it for local tests |
| `MOJ_NO_CACHE=1` | disables the local cache |
| `MOJ_UA_FILE`, `MOJ_USER_AGENT` | extra User-Agent. See the note below |

Every CLI identifies itself to the server as `<tool>/<build>` in the User-Agent. If the file
`/etc/moj/user-agent` exists, or if `MOJ_USER_AGENT` is set, the CLI sends that value first. On a
contest machine, that value is the User-Agent of the site image browser. With it, the CLI passes the
per-site browser gate and uses the same machine key as the browser. See `cdmoj/docs/MANUAL-ADMIN.md`,
section 7. The server separates web requests from CLI requests by this marker.

To test against a local server:

```bash
export MOJ_URL=http://127.0.0.1:8080 MOJ_HOST=moj.charge.naquadah.com.br
```

## Interactive editor (recommended)

```bash
moj login
moj edit competicao#meu-problema     # clones, if needed, and opens the menu
```

The menu shows the fields of the page. Type a number or a letter to edit a field:

```
── Editing competicao#meu-problema  (folder ./meu-problema) ──
  1) Title      2) Author    3) Tags
  4) Statement (opens $EDITOR)   5) Examples (N)   6) Hidden tests (M)
  7) Solutions (good/wrong/slow/pass/upcoming)   8) Conf   9) Collections
  0) Public     L) Languages    r) Share folder    v) Preview
  w) SAVE (push)   P) Validate & Publish   i) Info/validation   q) Quit
```

- The statement and the solution code open in your `$EDITOR`.
- Title, author and tags are text fields.
- Examples, tests and solutions have submenus to add, edit and remove.
- `8) Conf` has shortcuts for the common options: `calibrafactor`, `ULIMITS`, `CALIBRATIONTL`,
  `ALLOWPARALLELTEST`, `STOPWHEN`, and the **parallel problem** ones: `7) CPUNEEDED` (CPUs per
  test — OpenMP/MPI), `8) SAMENUMA` (same NUMA node) and `9) MAXPARALLELTESTS` (ceiling of tests
  at once). `10) FUNCTION_LANGS` declares the **function-submission** languages: in these
  languages the student editor opens empty. `11) TLMETHOD` selects the **time-limit method**: `moj`
  (the default) or `kattis`. The calibration measures both methods. A change of method does not
  require recalibration. `12)` writes the Kattis parameters (`KATTIS_AC_TO_TIME_LIMIT`,
  `KATTIS_TIME_LIMIT_TO_TLE`, `KATTIS_TIME_RESOLUTION`). A change of a parameter requires
  recalibration. `13) TLCLOCK` selects the **time-limit clock**: `wall` (wall clock, the default) or `cpu`
  (CPU time). With `cpu`, the wall clock is only a larger ceiling. Do not use `cpu` in a parallel problem.
  `14) WALLTL` writes the minimum of that ceiling, in seconds. A change of the clock or of `WALLTL`
  requires recalibration. `15) TLUNIFIED` turns on the **single TL**: the same time limit in every language, the
  largest among them. A change of the single TL requires recalibration. It also allows raw editing of the file. Guides:
  `mojtools/docs/problema-paralelo.md`, `mojtools/docs/submissao-de-funcao.md` and `cdmoj/docs/PACOTE.md`
  ("Time-limit methods", "Time-limit clock" and "Single TL").
- `9) Collections` marks the problem in existing collections. It also creates a new collection.

## `moj` commands

| Command | What it does | Example |
|---|---|---|
| `moj login` · `logout` · `whoami` | Manages the session. `logout` ends the session on the server. `whoami` shows if you can create problems. | `moj whoami` |
| `moj edit [<id\|dir>]` | Opens the interactive editor. | `moj edit apc#vetor1` |
| `moj ls [mine\|shared\|public]` · `moj repos` | Lists problems and orgs. | `moj ls mine` |
| `moj info [<id>]` | Shows everything about the problem: owner, public, collections, validation, counts. | `moj info apc#vetor1` |
| `moj new <org> <prob>` | Creates the package skeleton in `./<prob>`. `<org>` is the org of the id `<org>#<prob>`. `<prob>` is a lowercase slug `[a-z0-9._-]`. The CLI rejects other formats and suggests the right one. | `moj new apc vetor1` |
| `moj clone <id> [dir]` | Downloads the whole package: statement, conf, examples, tests, solutions, `scripts/` and `tests/score`. | `moj clone apc#vetor1` |
| `moj test [dir] [--run [sol]]` | Runs the local preflight. With `tests/score`, it checks the groups: distribution, orphan test, invalid line. It rejects an invalid `CPUNEEDED`/`SAMENUMA`/`MAXPARALLELTESTS`/`ALLOWPARALLELTEST`/`TLMETHOD`/`KATTIS_*`/`TLCLOCK`/`WALLTL`/`TLUNIFIED` (the server's rule). It rejects `TLCLOCK=cpu` with `CPUNEEDED` greater than 1. `--run` judges locally with mojtools. It requires Linux and bwrap. On a parallel problem it warns when the machine has fewer CPUs than `CPUNEEDED` (the time measured here is not a TL). | `moj test --run` |
| `moj push [dir] [--force] [--overwrite]` | Sends the package. It creates or edits the problem. The upload is complete, with `scripts/`. It refuses when the problem changed on the server after your last `clone`, `pull` or `push`. `--overwrite` sends over it. `--force` skips the preflight and the title check. It exits with 0 when the upload worked, also when nothing changed. It exits with 1 on any failure, always with a message. Invalid session: run `moj login`. | `moj push` |
| `moj pull [dir] [--force]` | Brings the server changes into the folder: web editor or another author. It replaces only the package files. It refuses when the folder has changes that you did not send. `--force` copies the folder to `<folder>.local-YYYYMMDD-HHMMSS` and brings the server version. | `moj pull` |
| `moj doctor` · `moj version` · `moj update` | Diagnoses the environment · compares the build · updates the CLI. | `moj doctor` |
| `moj checker <dir> <checker.cpp> [--force]` | Installs a testlib checker. It requires local mojtools (`MOJTOOLS_DIR`). It refuses to overwrite an existing `scripts/`. `--force` replaces it. | `moj checker ./p chk.cpp` |
| `moj validator [<dir>] [<validator.cpp>]` | Testlib INPUT validator (`scripts/validator.cpp`): with the file, it installs it; it always compiles it with your `g++` and runs it on `tests/input/*` with the same script the judge uses. Exits 1 if some input is invalid. It requires local mojtools. Guide: `mojtools/docs/validador-testlib.md`. | `moj validator . validator.cpp` |
| `moj interactive <dir> <referee> [--score]` | Installs the interactive-problem driver and writes `SAMPLE=no` in `conf`. It requires local mojtools. | `moj interactive ./p ref.cpp` |
| `moj fn <dir> [--langs …] [--force]` | Installs the function-submission drivers in 5 languages, with an anti-IO sentinel, and writes `FUNCTION_LANGS` in the `conf`. It requires local mojtools. | `moj fn ./p --langs c,py` |
| `moj preview [dir] [--lang en\|es]` | Renders the statement as HTML and opens it in the browser. `--lang` renders the translation, with the translated title and explanations. | `moj preview --lang en` |
| `moj title [dir] [--lang en\|es] [<title>]` | Shows or sets the title. With `--lang`, the title of the translation. It writes to `.moj-id`. It applies on the next `push`. | `moj title . --lang en "Sum"` |
| `moj download [<id>] [file] [--sha <sha>]` | Downloads the whole package. `--sha` downloads the version of that commit. | `moj download apc#vetor1` |
| `moj upload [<id>] [dir\|file] [--force] [--overwrite]` | Uploads the whole package. It has the same lock as `push` (`--overwrite` sends over it). The CLI packs a directory. It excludes `.git`, caches, `.moj-id` and `.moj-base`, and generates a `.moj-meta.json` with the title, collections and languages from `.moj-id`. Formats: `.tar.gz`, `.tar.bz2`, `.tar.zst`, `.zip`. A missing meta keeps the server values. A tar without the `tags` file keeps the tags. A package missing a test whose input is a directory in the problem is refused; `--force` confirms deleting it. | `moj upload apc#vetor1 ./vetor1` |
| `moj languages [dir] [c,cpp,py,…\|all]` | Sets the list of submission languages of the problem. Without an argument, it shows the list. `all` allows all standard languages. It writes to `.moj-id`. It applies on the next `push`. Required for function or ban problems: without it, a language switch bypasses the driver. | `moj languages ./p c,py` |
| `moj export <id> [file.tar.gz]` · `moj import <package> <dir> [prob]` | Exports in the ICPC/Kattis format. Imports a Kattis package as a MOJ problem. The `.kattis.json` file keeps the round-trip lossless. | `moj export apc#vetor1` |
| `moj rm <id> [--yes]` | Removes the problem from the bank and from training. It asks for confirmation with the id. With `--yes` (or `-y`), it does not ask: use it in scripts. | `moj rm apc#old` |
| `moj log [<id>] [-n N]` · `moj log [<id>] <sha>` | Shows the git history of the problem. Every save and every upload is a commit. With `<sha>`, it shows `git show -p`. | `moj log apc#vetor1 -n 5` |
| `moj restore [<id>] <sha>` | Restores the version of the commit as a new commit. The history stays. Public and collections stay. It asks for confirmation with the sha. | `moj restore apc#vetor1 a1b2c3` |
| `moj validate [<id>] [--no-wait]` | Runs the quality gate without publishing. It checks the package (static: statement, examples, tests, presence of a `good`). It queues the calibration on the judge, which runs the solutions. It waits for the report and prints `moj check`. `--no-wait` does not wait. The problem stays private. Warning: every call triggers a new calibration. To only check, use `moj status` or `moj check`. | `moj validate apc#vetor1` |
| `moj public [<id>] on\|off [--yes]` · `moj publish [<id>] [--yes]` | Publishes or unpublishes. Publishing makes the server check the package and calibrate. The org must allow public. If the problem is not ready yet, it shows the pending items and asks for confirmation (`--yes` shows them and goes on). | `moj publish apc#vetor1` |
| `moj calibrate [<id>] [--hosts h1,h2\|--all-judges\|--per-cpu] [--reuse]` · `--judges` · `--all-stale` | Calibrates the problem. `--hosts` uses the listed judges. `--all-judges` uses all online judges. `--per-cpu` uses one judge per CPU model. `--reuse` reuses the result of the solutions that did not change since the last calibration on that judge and runs only the rest (their time is the one measured before; without the option everything runs, and a queued request without it wins over one with it). `--judges` lists the fleet. `--all-stale` recalibrates all your problems marked "needs recalibration". Repeating does not duplicate. | `moj calibrate --reuse` |
| `moj status [<id>]` · `moj check [<id>]` | Without id: system health. With id: problem QA: package (static check), TL per judge, `good` solution without TL, solutions against their category, inputs (validator) and the line `pronto: SIM` (ready) or the pending items. It shows the time-limit method (`TLMETHOD`) and the TL by the other method. It shows the `TL OVERRIDE` warning when the conf has `TLOVERRIDE`. It shows why the problem "needs recalibration": date, checksums and commits. | `moj check apc#vetor1` |
| `moj board` | Shows the dashboard of your problems: public, package, calibrated, solutions, ready, and what needs review. | `moj board` |
| `moj calib [<id>]` | Shows the full calibration: each judge, each solution, each test `{name,code,time,tl}`. Each solution comes with the server's judgement (`✓ conforme`, `≈ conforme, outro motivo`, `✗ DIVERGENTE`, `✗ NÃO RODOU`) and an "expected; got" line. It shows the two time-limit methods: the table of each judge by both, the check of each solution by the other method and the "if you switch the method" summary. It also shows the inputs that the validator rejected. It shows the time-limit simulation: with the measured times, the time limit of each setting (MOJ factor, Kattis resolution), the solutions that would get the wrong verdict and the suggestion for each method. Shows `⏳ calibrando` while one is in flight (which judge, how long ago) and marks `DESATUALIZADO` the judge that calibrated another package version. Its solutions are not served: recalibrate. `--json` prints raw JSON. | `moj --json calib apc#vetor1` |
| `moj issues [<id>] [--all]` · `moj issues show [<id>] <n>` | Lists the problem issues (the team review) or shows one with its comments. Only who edits the problem sees them. An open issue = the problem is not ready. | `moj issues apc#vetor1` |
| `moj issues new [<id>] "<title>"` · `moj issues comment\|close\|reopen [<id>] <n>` | Opens, comments, closes or reopens. The text comes from `-m "<text>"` or from `-F <file>` (`-F -` = stdin); stdin is never read without `-F -`. Issues live on the server, outside the package. | `moj issues close apc#vetor1 2 -m "fixed"` |
| `moj calib-report [<id>] [--host <judge> --sol <name>] [-o out.html]` | Downloads the `report.html` of a calibrated solution. Without `--host` and `--sol`, it lists the available ones. | `moj calib-report apc#vetor1` |
| `moj testrun [<id\|dir>] <file> [--report out.html] [--no-wait]` | Runs one solution on the judge, with the sandbox and the TL of a real submission. It does not enter the history or the scoreboard. It requires edit permission. | `moj testrun apc#vetor1 sol.cpp` |
| `moj testrun-status <run> [--report out.html]` | Queries a queued testrun. | `moj testrun-status 1f3a…` |
| `moj mkdir <org>` · `moj share <org> <login>` · `moj unshare <org> <login>` | Creates an org. Adds or removes a member. Warning: the login must exist in training and must be allowed to create problems. Otherwise the server answers 404 or 403 and writes nothing. Removing does not validate. | `moj share apc ta.ana` |
| `moj org list\|create\|members\|public\|rm` | Manages orgs: members and the public lock. An org is born private. Only the org admin changes the lock. `rm` removes an empty org. | `moj org public apc on` |
| `moj mv <id> <org>` | Moves a draft to another org. The id changes to `<org>#<prob>`. It refuses a public problem or a problem in use. | `moj mv ana#p apc` |
| `moj collection ls\|show\|create\|add\|remove\|rename\|delete\|status` | Manages collections. `create "<name>"` creates. `add` and `remove` mark and unmark a problem. `show` lists. `rename` and `delete` work for the collection owner. The server re-tags in the background. The CLI follows until the end. `--no-wait` does not wait. In the folder of the problem: `moj collection add "<collection>"`. | `moj collection add apc#vetor1 "APC 2026.1"` |

## Problem package (files)

The complete format reference is `cdmoj/docs/PACOTE.md`. It is the single source for the files, the
`.moj-meta.json` and `.moj-id` metadata, orgs, collections and the cycle validate → calibrate →
publish. The recipe to build a package from scratch is in `mojtools/README.md`. Below is the summary
for CLI users.

The title is a field. It is not a line in the text. Locally, the title lives in `.moj-id`
(`.title`). On upload, it becomes `display_title` in the server `.moj-meta.json`. The renderer
injects the `<h1>`. A `% Title` at the top of the statement is legacy. The renderer removes it.
Because of this, `moj push` and `moj upload` require a title.

```
<prob>/
  docs/enunciado.md         # statement in Portuguese (.md | .org | .tex). It requires ## Entrada and ## Saída.
                            #   No "% Título" (the title is a field). Images: embedded base64.
  docs/enunciado.en.md      # (optional) the translation (en, es). Same sections (## Input / ## Output).
  docs/notes/sample1.md     # (optional) explanation of each example (1 markdown per example)
  docs/notes/sample1.en.md  # (optional) the translated explanation. Without it, the example shows the PT one.
  docs/solucao.md           # (optional) editorial. Only the author sees it. It never goes to the student.
  docs/solucao.en.md        # (optional) the translated editorial (goes into the EN editorial document).
  conf                      # TL, ulimits, STOPWHEN, SAMPLE=no. Shortcuts in 'moj edit', option 8.
  author                    # authors, 1 line
  tags                      # 1 tag per line
  tests/input/sample1  tests/output/sample1   # examples (paired; shown in the statement).
                            #   No example: SAMPLE=no in conf (see below).
  tests/input/<name>   tests/output/<name>    # hidden tests (judging)
                            #   Input as a DIRECTORY (tests/input/<name>/, several files): push does not send it
                            #   (the server keeps its own) and clone does not bring it (it lists them); it changes
                            #   by `moj upload` of a copy that has it. An upload without it is refused
                            #   (dir_tests_dropped); `moj upload --force` confirms deleting it.
  tests/score               # (optional) score groups per subtask. It travels in push and clone.
  sols/{good,wrong,slow,pass,upcoming}/<file>   # solutions by category (good = accepted)
  scripts/                  # (optional) special judging (compile, compare, checker, referee).
                            #   It travels in push and clone: content, +x and symlinks.
                            #   A change in scripts/ triggers recalibration on the judge.
  .moj-id                   # local pointer (id, repo, prob, title, translated titles,
                            #   collections, languages, public). It is not uploaded.
```

**Problem without an example.** In function submission, interactive problems, custom languages and
other cases, a sample input and output make no sense to the student. In these problems:

1. Do not create `tests/input/sample*`.
2. Put `SAMPLE=no` in `conf`. With the CLI: `moj edit` → 8 (conf) → 6. In the web editor: tab
   **Limits**, option **this problem has no samples**. `moj interactive` already writes the line.
3. Explain the example in the statement text, in a section `## Exemplo`.

With `SAMPLE=no`, the statement shows no sample box and there is no sample to download. The `moj
push` preflight and the server validation require one of the two: at least one `sample*`, or
`SAMPLE=no`. A hidden test is never shown as an example. The `SAMPLE` line does not trigger
recalibration.

**Languages.** Portuguese is required. A translation is a file next to it, with the language code
in the name. The title of the translation lives in `.moj-id` (`titles`): `moj title . --lang en
"Hello World"`. In `moj edit`, option `t` handles translations and option `e` the editorial in each
language. `moj push` and `moj clone` carry everything. In a clone, removing `docs/enunciado.en.md`
and running `push` removes the translation on the server.

On the server, the metadata lives in `.moj-meta.json`: `display_title`, `public`, `collections`,
`languages`, `owner`. The server generates this file from what you send. You do not edit it.

`languages` is the list of allowed submission languages of the problem. An empty or missing list
allows all. Example: `["pddl"]` for a problem that accepts only PDDL. The list round-trips in
`.moj-id`: `clone` → `moj languages` → `push`.

`moj push` sends the title, collections and languages from `.moj-id`. `moj upload` uploads a whole
`.tar` or `.zip` and sends the same fields. From a directory with `.moj-id`, the CLI generates the
`.moj-meta.json` inside the tar. From a tar made by `moj download`, the real meta is already there.
In both cases, the server reads only the content fields: title, collections and languages. A missing
field or `[]` keeps the server value. `public` and `owner` never come from the tar.

## Implicit id and team work

Inside the folder of a problem, or inside one of its subfolders, the `<id>` is optional. The CLI
reads the id from `.moj-id`. A name without the org uses the org of `.moj-id`. Example: in a folder
of the org `apc`, `moj publish vetor1` means `moj publish apc#vetor1`. Exception: `moj rm` and
`moj mv` always ask for the full id. `moj status` without an id still shows the system health. For
the problem, use `moj check`.

Two people can work on the same problem: one on the web and one with the CLI, or two with the CLI.
The lock prevents one person from erasing the work of the other without a warning:

1. `moj clone` records the baseline of the folder: the server revision (`base_rev` in `.moj-id`) and
   the file `.moj-base`.
2. `moj push` sends the revision. If the problem changed on the server after it, the server refuses.
   Nothing is sent. The message tells who changed it and when.
3. Run `moj pull`. It brings the server version. Then run `moj push`.
4. If the folder has changes of yours, `moj pull` refuses and lists the files. Run `moj pull --force`.
   It copies the folder to `<folder>.local-YYYYMMDD-HHMMSS` and brings the server version. Compare the
   two folders with `diff -r` and apply your changes again.
5. To send your version over the server version, run `moj push --overwrite`.

`moj pull` replaces only the package files. Other files in the folder stay, for example a
`gerador.py`. A file that the server removed is removed from the folder too.

Warning: the web editor has the same lock. It shows who changed the problem and offers **Recarregar**
(Reload) or **Salvar por cima** (Save over it). `moj upload` has the same lock and the same
`--overwrite`.

A folder cloned before this version has no baseline. The first `moj pull` compares the folder with
the server. If they are equal, it records the baseline. If they differ, it refuses and suggests
`--force`. The format of `.moj-id` and `.moj-base` is in `cdmoj/docs/PACOTE.md`, section 6.

## Competitor CLI (`moj-comp` / `moj comp …`)

`moj-comp` is the CLI of the student or competitor inside a contest.

| Command | What it does |
|---|---|
| `login <cid\|url>` | Logs into the contest with the credentials from the organization. |
| `fetch` | Downloads all statements, in every language the contest offers (`A.html`, `A.en.html`…), and the samples of each problem in `samples/<letter>/`. You work without network. |
| `problems` · `score` · `news` | Lists problems (with the statement languages of each one) · shows the scoreboard (anonymous scoreboard: only the summary — how many solved how many, per problem, quartiles) · shows announcements. |
| `statement <letter> [--lang en\|es]` | Downloads one statement. Without `--lang`, every offered language. With a language the contest does not offer, the CLI refuses and lists the available ones. |
| `samples <letter> [--dir folder]` | Downloads the statement samples as files: `samples/<letter>/<name>.in` and `.out`. `fetch` already does this for every problem (the kit's `samples/` folder). A statement uploaded ready-made by the organization has no samples as files: the CLI says so. |
| `submit <letter> <file> [--no-wait]` | Submits and waits for the verdict. With `--no-wait`, it submits and exits immediately. |
| `wait [id…]` | Waits for the verdict of the pending submissions. Without an id, it waits for all of them. |
| `subs` | Lists your submissions and verdicts. |
| `clar ls` · `clar ask <letter\|geral> <text>` | Lists and asks questions to the judges. |
| `time` · `doctor` · `update` | Compares the clock · diagnoses · updates. |
| `outbox` · `sync` · `monitor` | Shows the offline queue · resends now · watches the network outage. |

**Wait for the verdict.** `submit` waits until the verdict comes out, with no time limit. In a terminal, a line
shows the waiting time. After 60 s, the CLI tells you that it is slow. To stop waiting, press Ctrl-C. The
submission stays in the judge queue. To wait again, run `moj-comp wait`. To see the list, run `moj-comp subs`.

**Offline mode.** When `submit` cannot reach the server, the CLI packs the submission. The package is
encrypted with the public key of the contest, received at login. The package carries the current UTC
time, corrected by the measured clock offset. `moj-comp monitor` watches the network. When the
network returns, it resends by itself and shows the verdicts in the next rounds. The submission counts at the stamped time. The route is
`/contest/offline-submit`. A signed beacon from the server and the arrival time bound the stamp. See
`cdmoj/docs/FLOW.md`, section 7½. The competitor guide is at `/contest/cli.html` on the server.
Requirements: `bash`, `curl`, `jq` and `openssl`.

Several subcommands accept a Portuguese alias: `baixar` = `fetch`, `noticias` = `news`,
`relogio` = `time`, `reenviar` = `sync`. In the other layers: `maquinas` = `machines`,
`test-run` = `testrun`. Use the one you prefer.

The same CLI serves open training, without the offline mode. Run `moj-comp login treino` with your
site account. Then use `problems <search>`, `statement <org#slug> [--lang en]` (writes `slug.html`
and one `slug.<lang>.html` per translation), `submit <org#slug> <file>` and `subs`. The training
guide is at `/treino/cli.html`.

**Contest address.** A team logs in only at the contest address: `https://<cid>.moj.naquadah.com.br`. The server
refuses a team at another address (the IP or the main site) with `HTTP 403` and the code `host_required`. The CLI uses
the contest address by itself, for every contest command. Open training stays on the main site. `login <url>` accepts
the contest URL or `…/contest/?c=<cid>`, only from this server. With a URL from another server, the CLI refuses and
does not send the password. To test against a local server, use `MOJ_HOST`: the CLI changes the `Host` to
`<cid>.<MOJ_HOST>`.

**Queue limit.** In open training and in list contests, an account has at most 3 submissions waiting for a
verdict. The 4th one gets `HTTP 429` with the server message. Wait for a result and submit again. An error
response from the server never becomes an offline package.

## Contest management (`moj-contest` / `moj contest …`)

`moj-contest` creates, reuses and administers contests through the API. The same restrictions as the
web apply. The server enforces them.

There are two sessions:

1. The commands `create`, `template`, `export`, `duplicate`, `list`, `remove` and `priority` use the
   training session. Run `moj login`.
2. The admin commands require a session in that contest. Run `moj-contest login <cid>` with a
   `*.admin` account of the contest. The token lives in `~/.config/moj/token-<cid>`. It does not
   replace the training session.

The target contest comes from `-c <cid>` or from `MOJ_CONTEST`.

| Command | What it does | Example |
|---|---|---|
| `login <cid> [-u login]` · `logout [<cid>]` · `whoami` | Manages the per-contest session. `logout` ends the session on the server. | `moj-contest login prova1 -u ana.admin` |
| `create [spec.json\|-] [--template <name>] [--id --name --start --end] [--mode icpc\|obi\|treino\|heuristic] [--empty] [--modules a,b]` | Creates the contest. It accepts a JSON spec, a saved template, or both. It requires at least one problem. `--mode` picks the scoreboard (default `icpc`; `obi` = score per test; `treino` = exercise list; `heuristic`). The mode does not change after creation: to switch, export the spec, edit `mode` and create again. `--empty` creates the empty room. `--modules` turns modules on at creation. | `moj-contest create --empty --id lab1 --name "Lab 1" --mode obi --end 1790000000` |
| `list` · `show <cid>` | Lists your contests · shows the summary of one, with the enabled modules. | `moj-contest show lab1` |
| `export <cid> [file] [--full]` | Writes the contest spec to a file. Without credentials. It carries the `modules{}` section with the data of each enabled module. Without secrets. | `moj-contest export lab1` |
| `duplicate <cid> [--id --name --start --end --users-from treino \| --copy-users]` | Copies a contest. Without users, unless you ask. The round plan follows the new dates. `--copy-users` brings its accounts (teams and role accounts, with the SAME passwords; disabled and disqualified ones are left out; the admin keeps its password too). Only the contest owner or a superadmin. The copy does not inherit the training accounts: request them with `--users-from treino` (required if the contest has the `inscricoes` module). In `create`, `--users-copy-from <cid>` brings the accounts of any contest of yours. | `moj-contest duplicate lab1 --id lab2 --copy-users` |
| `template list\|show\|save <name> (--from-contest <cid> [--with-problems] \| --from-file f)\|rm\|rename` | Manages named templates on the server. | `moj-contest template save lab --from-contest lab1` |
| `modules [list]` · `modules on <ids>` · `modules off <ids>` | Manages the contest modules. `list` shows on or off, if each module has data and, with 🔒, the missing prerequisite (e.g. `inscricoes` needs the training accounts — the server refuses to turn it on without it). Turning off never deletes data. Ids: `sedes maquinas rodadas documentos baloes coortes inscricoes telao classificacao virtual esqueletos`. The module `virtual` (virtual participation: training accounts redo the ended contest) turns on only when the contest is not secret, is ICPC, and ALL problems are public in training; else the API answers 422 `virtual_not_eligible`. The module `esqueletos` turns on only with the built-in editor; else the API answers 422 `editor_required`. | `moj-contest -c lab1 modules on baloes,documentos` |
| `esqueletos [ls]` · `esqueletos show <lang>` · `esqueletos set <lang> --from <file\|->` · `esqueletos off <lang>` · `esqueletos reset <lang>` | Manages the code skeleton that the team editor shows (module `esqueletos`). Each language uses the MOJ default, a custom skeleton (`set`) or none (`off`). `reset` goes back to the default. Writing turns the module on. The module needs the built-in editor on. | `moj-contest -c lab1 esqueletos set c --from skeleton.c` |
| `settings get` · `settings set k=v …` | Reads and writes the settings. ICPC penalty: `penalty_minutes=10`, `penalty_verdicts=wa,tle,mle,rte,ce`. Empty value: no verdict penalizes. Judge pool: `judges=cpu1,cpu2`. Empty: any online judge. Judging priority: `priority=lista-publica`, `lista-privada` or `prova`. The change goes to the audit log. Contest timezone: `tz=America/Santiago`. Empty: the installation default. Login opening: `login_start=<epoch>`. Empty or `0`: removes it, and the login opens at the start of the round. Screen language: `locale=pt`, `en` or `es`. Empty: automatic, each person sees the language of their browser. Verdict rule: `verdict_rule=first` (the first failing test, samples first) or `worst` (the most severe test). A new ICPC contest starts with `first`; the other modes, with `worst`. Only what changes is written; with a wrong value, nothing is written. | `moj-contest -c lab1 settings set manual_verdict=true` |
| `extend <+min\|epoch> [--group <regex> [--reason <txt>]]` | Extends the end. With `--group`, only for the matching logins. | `moj-contest -c lab1 extend +30 --group '^sala2'` |
| `problems ls\|add <id> [--name N] [--letter L]\|rm <letter>\|rename <letter> <name>\|reorder <L1> <L2>…\|langs <letter> <l1,l2\|->\|judges <letter> <h1,h2\|->` | Manages the contest problems. `langs -` and `judges -` inherit from the contest again. | `moj-contest -c lab1 problems add apc#vetor1 --letter A` |
| `problems titles [<letter>]` · `problems apply-titles [<letter>…]` | Without `--name`, the problem name is the bank title in the contest language (the `LOCALE`), or the Portuguese title. `titles` shows the PT/EN/ES titles of each problem: `←` marks the current name and `*` marks the contest language. Change the name with `rename`. `apply-titles` replaces with the title in the contest language the names that are a bank title in another language. A custom name does not change. | `moj-contest -c lab1 problems titles A` |
| `problems search <q> [--collection C]` · `problems draw [--collections "A,B"] [--tags a,b] [--count N] [--difficulty d] [--match any\|all] [--seed s] [--add] [--include-private]` | Searches the public bank. Draws by collection, tag and difficulty. `--add` adds the result with the name in the contest language. `--include-private` adds the contest owner's private problems (default: public only; private ones are marked 🔒). | `moj-contest -c lab1 problems draw --tags graphs --count 3 --add` |
| `users ls [--include-disabled]\|add <login> [--pass P] [--name N] [--email E]\|reset <login>\|rm\|disable [--undo]\|logout <login>\|set-password-all <password> [--include-disabled]` | Manages the users. `add` without `--pass` draws a password and prints it. A `:` in `--name` is saved as `∶` (looks the same: the scoreboard uses `:` as a separator) and `add` prints the saved name. The global change asks for confirmation. By default it skips disabled accounts. | `moj-contest -c lab1 users add ana` |
| `users convert [--apply] [--logout-all] [--csv FILE]` | **Contest with Free Training users**: converts them into the contest's OWN accounts. Without `--apply` it shows the preview and writes nothing. With `--apply`, each participant gets a NEW password; history and scoreboard stay; each team becomes ONE account and its members no longer log in with their own. It asks for `sim` before the contest and for the contest id after the start. **It cannot be undone.** `--csv` writes the credentials to a file only you can read. In `users ls`, whoever logs in with the training account shows `🔗treino`; `disable --undo` re-enables a disabled shared participant. | `moj-contest -c exam1 users convert --apply --csv creds.csv` |
| `users absent [--apply] [--undo BATCH]` | **Disqualify who did not log in.** A team with no login during the contest and no submission goes. A team in a published classification stays. Without `--apply` it shows the preview and writes nothing. With `--apply` it asks for `sim` and disqualifies. The result is a batch. `--undo BATCH` brings the batch back to the scoreboard. If the report was already published, publish it again. | `moj-contest -c lab1 users absent --apply` |
| `regions show\|get [file]\|set <file.json> [--dry-run] [--mode simple\|rules\|tree] [--rename OLD=NEW]\|who <login>\|assign <login> <site>\|assign --csv <file> [--dry-run]\|unassign <login>\|map [--csv]` | **Sites**, by the server rule: the stored site wins; otherwise the deepest regex that matches the login. A parent adds up its children, and a cut (`view`) is never a site. `show` prints the tree with how many teams each site has, who stopped at a parent and who has no site. `set` checks the regex (the subset that matches the same in the browser and on the server) and refuses if someone changed the sites since your `get`. `--dry-run` shows what changes without writing. `--rename OLD=NEW` (repeatable) tells that the site was renamed: the staff scope (`region:`), the browser gate and the big screen follow; after it writes, the CLI warns about what still points to a site that does not exist. `assign` on a team member writes to the TEAM; registered teams and individuals keep the site in the registration. CSV: lines `login,site` (an empty site removes it). | `moj-contest -c exam1 regions assign --csv sites.csv --dry-run` |
| `sessions` · `dashboard` · `score` · `audit [n]` · `access [day]` · `news ls\|add\|rm` | Operates the contest. | `moj-contest -c lab1 dashboard` |
| `report [file]` | Downloads the static contest report: a browsable offline site with scoreboard, statements, runs without code, anonymous clarifications, statistics and staff tasks. | `moj-contest -c lab1 report` |
| `rounds ls` · `rounds add <slug> --name N --start … --end … [--kind warmup]` · `rounds set` | Manages rounds: warm-up and official contest in the same contest. Dates accept epoch, `+90m`, `+2h` or `"YYYY-MM-DD HH:MM"`. | `moj-contest -c lab1 rounds add aq --name Warmup --start +1h --end +2h --kind warmup` |
| `rounds problems <slug> [ls\|set <id,id…>\|add <id>\|rm <letter>]` | Sets the problems of each round. They go live when the round is promoted. You can use every problem the contest owner can see: public, own, as collaborator or from the org. | `moj-contest -c lab1 rounds problems aq set apc#a,apc#b` |
| `rounds colors <slug> [ls\|set <json>\|set A=RRGGBB,B=RRGGBB[,sonic]\|clear]` | Sets the balloon colours of the round. The live round saves at once. The planned round applies them on promotion. `clear` makes the round inherit the colours in force. | `moj-contest -c lab1 rounds colors prova set A=FF0000,B=0000FF` |
| `rounds promote [--force]` | Archives the live round and puts the next one live. It refuses with a job in flight, a pending verdict or an open review. With a frozen scoreboard, it is accepted only from the end of the contest for every site + 1 minute. `--force` does not override this rule. `rounds ls` lists the blockers. It asks for the contest id. | `moj-contest -c lab1 rounds promote` |
| `rounds undo` | Undoes the last promotion: the archived round goes back live with everything (submissions, verdicts, clarifications, scoreboard) and the round that went live goes back to planned. It works only while the live round has had no activity; if not, it tells why. It asks for the contest id. | `moj-contest -c lab1 rounds undo` |
| `rounds publish\|unpublish <slug>` · `rounds archive <slug> [file]` · `rounds rm <slug>` | Releases the scoreboard of an archived round · downloads the raw archive · deletes a round that never went live. | `moj-contest -c lab1 rounds archive aq` |
| `cohorts ls` · `cohorts add\|set <id> [--name N] [--regex R] [--sees a,b] [--private\|--public] [--unranked\|--ranked] [--default]` · `cohorts rm <id>` · `cohorts assign <login> <id>` · `cohorts materialize` · `cohorts release [on\|off]` | Manages scoreboard cohorts: official and guest teams. A private cohort does not appear on the public scoreboard. `--unranked` interleaves without taking a position. `--sees` says which cohorts that one sees. `--default` is the cohort of logins that match no regex. `release` releases the results. | `moj-contest -c lab1 cohorts add ccl --regex '^ccl' --private` |
| `inscricoes link` · `inscricoes link --novo` · `inscricoes link --revogar` | **Super secret contest**: shows the private registration link. Without the link key, the registration page answers as if the contest did not exist. Send the link only to the private group. `--novo` generates another link, and the previous one stops working. `--revogar` deletes the link, and nobody from outside can register. Only the contest admin receives the link. In a common contest, the command shows the public link. | `moj-contest -c sec1 inscricoes link --novo` |
| `machines [--round <slug>] [--csv]` | Shows team × IP × User-Agent of the round. It flags who changed machine. It suggests the gate substring. | `moj-contest -c lab1 machines --csv` |
| `ua-gate show` · `ua-gate check <login>` · `ua-gate set [--mode enforce\|observe\|off] [--from-login REGEX --expect '\\1'] [--region 'Site=part']… [--regex 'REGEX=part']… [--exempt REGEX]… [--fallback S]` | Configures the per-site browser gate. `show` lists the rules. `check` tells the expected part for a team. `--from-login` derives the part from the login. `--region` overrides one site. `--exempt` is the exemption. `--mode observe` shows who would be outside (panel and anomalies) without blocking anyone; turning it on with no rule is refused. Warning: `--region`, `--regex` and `--exempt` replace the whole list. | `moj-contest -c lab1 ua-gate check teambrspso001` |
| `docs ls` · `docs gen [info\|caderno\|times\|editorial…] [--lang pt\|en\|es\|both\|all]` | Lists and generates the contest documents as PDF and HTML. | `moj-contest -c lab1 docs gen caderno --lang en` |
| `docs get <info\|caderno\|times\|all> [--lang …] [--fmt pdf\|html\|odt] [-o file]` | Downloads a document. Any contest account can use `ls` and `get`. They show only published documents. `--fmt odt` downloads the **editable .odt** of the generated document (`.admin`/`.cjudge` only): fix in LibreOffice what the Markdown left off (spacing between elements, an oversized image), export to PDF and upload it with `docs upload`. | `moj-contest -c lab1 docs get caderno -o booklet.pdf` · `moj-contest -c lab1 docs get caderno --fmt odt` |
| `docs publish <type> [--lang pt] [--news]` · `docs unpublish <type>` | Publishes to the site and to the "Prova" section. `--news` creates the announcement with the PDF. | `moj-contest -c lab1 docs publish caderno --news` |
| `docs cover <cover.pdf> [--lang pt]` · `docs cover --rm` | Sets the booklet cover as PDF. `--rm` returns to the generated cover. | `moj-contest -c lab1 docs cover cover.pdf` |
| `docs logo <image>` · `docs logo --rm` | Logo at the top of every page of the problem set and the editorial, and on the generated cover (PNG, JPEG, WebP or SVG, up to 5 MB; applies to all three languages). `--rm` removes it. | `moj-contest -c lab1 docs logo logos.png` |
| `docs upload <type> <doc.pdf> [--lang pt]` · `docs upload <type> --rm` | Uploads the finished document. It wins over the generated one. `--rm` returns to the generated one. | `moj-contest -c lab1 docs upload caderno final.pdf` |
| `docs set caderno_version=v1.2 [errata=…] [cover_note=…] [samples_table=true\|false]` · `docs text <info\|capa> [--show\|--from file\|--reset]` | Edits document data and texts. `samples_table=true` lays out the problem set samples as a "Sample input N \| Sample output N" table (SBC mold); the default is stacked boxes, like on the site — samples with long lines look better that way. Texts are Markdown with `{{…}}` markers. `text capa --show` prints the MOJ default cover while it has not been edited (the default cover is a text too); `--reset` goes back to the default. | `moj-contest -c lab1 docs set caderno_version=v1.1` |
| `seed [--teams N] [--subs N] [--seed S]` | Populates a demo contest (`DEMO=1`) with synthetic data. | `moj-contest -c demo seed --teams 20` |
| `remove <cid>` | Takes the contest off the air. Only the contest owner or the super-admin can do it. Type the id to confirm. | `moj-contest remove lab1` |
| `priority <cid> <priority>` | Changes the judging priority: `lista-publica`, `lista-privada`, `prova` or `super`. It requires the training super-admin. It is the only path to `super`. The change goes to the audit log of the contest and of the training. | `moj-contest priority maratona super` |

### The creation spec and the modules

A module is a group of contest features. A course exam turns on none. A lab exam on Maratona Linux
turns on `maquinas`. The Maratona turns on all. Turning a module off hides its panels in the admin. It
never deletes data.

You do not need to turn a module on before you use the feature. A command that writes the module data
turns the module on by itself: `rounds add` turns on `rodadas`, `cohorts add` turns on `coortes`,
`ua-gate set` turns on `maquinas`, `docs gen` turns on `documentos`. Only turning off is manual.

The JSON spec of `create` carries the `modules{}` section. Each key is a module. The value is `true`
or an object with the module data. A present object turns the module on, except with `on: false`.

```json
{
  "id": "lab1", "name": "Lab 1", "mode": "icpc", "end": 1790000000, "allow_empty": true,
  "modules": {
    "maquinas": { "ua_gate": { "mode": "enforce", "from_login": { "regex": "^team([a-z]{6})", "expect": "\\1" } },
                  "site_lock": { "enabled": true, "grace": 1200 } },
    "baloes":   { "colors": { "A": "FF0000" }, "during_freeze": false },
    "sedes":    { "regions": [ { "name": "Sorocaba", "regex": "^teambrspso" } ] },
    "rodadas":  true
  }
}
```

Sections: `sedes{regions, teams_meta, time_overrides}`, `baloes{colors, during_freeze}`,
`coortes{cohorts}`, `maquinas{ua_gate, site_lock, nutella_url}`, `rodadas{active, rounds}`,
`documentos{config}`, `inscricoes{enabled, window}`, `telao{views}`, `classificacao{algorithm,
config}`, `esqueletos{langs}`. `export` returns the same section. It does not return secrets. `create` generates new
webcast keys from `views`. A section with the wrong type answers 422 `modules_spec_invalid`.

## Who can create

Creating problems, orgs and collections follows the same permission as creating contests. The
training admin grants it per user or by number of solved problems. `moj whoami` shows if you can.
Editing and sharing existing problems works for the owner and the collaborators.

## Quality gate

`moj push` runs the local preflight: title, statement, at least one example and one `good` solution.
The authoritative gate runs on the server. `moj publish` (same as `moj public [<id>] on`) makes the
server check the package and calibrate. The package check is static: HTML, examples, paired tests and
the presence of a `good` solution (it runs nothing). Calibration makes a judge run ALL solutions: the
`good` ones measure the TL, and each solution is checked against its category (table in
`cdmoj/docs/PACOTE.md` §10). The problem enters open training when the package check passes. If it is
not **ready** yet (package, calibration, solutions, inputs), publishing shows the pending items and asks
for confirmation. Follow it with `moj check [<id>]`: the last line says `pronto: SIM` or what is missing.

**Title required.** `moj push` refuses to send without a title. An empty `.title` in `.moj-id` or
the `moj new` placeholder count as no title. Without the title, the problem would get the folder
name. `moj upload` requires `display_title` in the package `.moj-meta.json`. The `--force` flag
allows sending without a title, in push and in upload. `MOJ_ALLOW_NO_TITLE=1` is still accepted.

## Local authoring with mojtools

Four commands need a checkout of [mojtools](https://github.com/cd-moj/mojtools) on your machine.
Put the checkout in `~/moj/mojtools`, next to the CLI repository, or set `MOJTOOLS_DIR=<path>`.

- `moj checker <dir> <checker.cpp>` installs a normalized testlib checker. See
  `mojtools/docs/checker-testlib.md`.
- `moj interactive <dir> <referee.{cpp,py,sh}> [--score]` installs the interactive-problem driver.
  See `mojtools/docs/problema-interativo.md`.
- `moj fn <dir>` installs the function-submission drivers.
- `moj test <dir> --run [sol]` judges locally with `build-and-test.sh`. It judges each
  `sols/good/*` or one given solution. Without a calibrated TL, it uses a transient TL from
  `CALIBRATIONTL`. It requires Linux with real bwrap. The sandbox is the same as the judge. On macOS
  and on hosts with fbwrap, the command explains and points to the remote flow: `moj publish` or
  `moj calibrate`, then `moj check`.

The `--run` output shows, per solution, the verdict, the per-test times measured on your machine
and the path of `report.html`:

```
judging locally (mojtools: /home/you/mojtools; transient TL 5s)…
  aula.java -> Accepted,100p. Pontos | 100 |
    times (TL 5s): 0.13 0.12 0.14 …
    31 test(s), worst 0.14s
    report: /tmp/tmp.a1B2c3/report.html
```

## macOS

The CLI runs on macOS with bash 4 or newer. Install it with `brew install bash`. The CLI refuses
Apple's `/bin/bash` 3.2 with a clear message. The native BSD utilities work: `base64`, `stat`, `md5`,
`readlink`. Local judging (`moj test --run`) does not run on macOS. The judge sandbox is Linux. Use
the remote flow: `moj publish`, `moj calibrate` and `moj check`.

## Token privacy

The session token does not appear in `ps`. The `curl` commands authenticate with
`-H @~/.config/moj/hdr-<contest>`. The login creates this file with permission 600. Old sessions get
the file on the first call. On a shared machine, another user sees only the file path. They never see
the token.

## Raw output (`--json`)

`moj --json <ls|board|status|check|calib|calibrate|testrun|testrun-status|log|restore> …` prints the
API response without formatting. Use it in scripts. In `moj-contest`, the global `--json` flag works
the same way.

## Glossary

| Term | Meaning |
|---|---|
| **contest** | an exam or list with a window, problems and accounts. It has a lowercase id, which becomes the subdomain |
| **problem** | a package with statement, tests and solutions. It has an id `<org>#<prob>` |
| **package** | the problem directory, with the files listed above |
| **org** | who edits a problem. It is the id prefix. An org is private by default |
| **collection** | a grouping label for problems. A problem can have several collections |
| **verdict** | the result of a submission: `Accepted`, `Wrong Answer`, `Time Limit Exceeded` and others |
| **TL** | time limit: the maximum run time per test. The judge measures the TL during calibration |
| **calibration** | the judge runs the `good` solutions and measures the TL per machine and per language |
| **judge** | the machine that compiles and runs the submissions |
| **scoreboard** | the ranking of the contest teams |
| **site** | the physical location of a multi-site contest. In MOJ, a site is a name and a regex on the login |
| **module** | a group of contest features, turned on by the admin |
| **round** | a stage of the contest with its own window and problems: warm-up, official contest |
| **token** | the session credential, stored in `~/.config/moj/` |
| **spec** | the JSON that describes a contest for `create`, `export` and the templates |

## License

GNU General Public License, version 2 (GPL-2.0-only). The full text is in [LICENSE](LICENSE).
