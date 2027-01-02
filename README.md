# blackarch-bootstrap

Turns a freshly installed Arch Linux into BlackArch with Openbox. Each BlackArch tool is installed the first
time you open it.

<!-- To edit the diagram, open docs/architecture.svg in https://app.diagrams.net and save it. -->
![blackarch-bootstrap runs blackarch-packages-installer and then blackarch-openbox-installer, whose configs directory holds the blackarch-config repositories as git submodules](docs/architecture.svg)

## 1. Install

You need:

- Arch Linux on a 64-bit Intel or AMD processor (x86_64)
- a user who can use sudo
- Internet, and 5 GB free; each tool that you open takes more

As that user, not as root:

```bash
$ sudo pacman --sync --refresh --sysupgrade --needed git
$ git clone https://github.com/jhonf-monterog/blackarch-bootstrap.git
$ cd blackarch-bootstrap
$ ./bootstrap.sh
```

Then reboot the computer and log in by typing your username and password. The keyboard is the Spanish one: if yours is
another, choose it on the login screen before typing the password.

## 2. Usage

Right-click on the desktop to open the menu. Once a tool is installed, you can also open it from a terminal by
typing its name, with `sudo` if it needs root.

![Desktop with the whole menu open and the tools of one BlackArch category, automobile](docs/menu.png)

## 3. Update

Open the menu and choose *system > update*.

Installing and updating replace the configuration files, such as `~/.bashrc` or `~/.vimrc`, and keep a copy of yours.
The first command shows which ones were replaced, and the second puts one back, which updates then leave alone:

```bash
$ blackarch-update --restore
$ blackarch-update --restore ~/.bashrc
```

## 4. Uninstall

```bash
$ blackarch-update --uninstall
```

It asks before changing anything. Then it removes the desktop, the BlackArch tools and the packages that were not in
your computer before, and puts back the files that were replaced. Your own files stay.

## 5. If something fails

Nothing is left half done: fix the cause and run the same command again. At the end, the lines with *FAILED* say what
failed, and the last one where the whole log is.

| Message | What to do |
|---|---|
| *Cannot reach the mirrors* | Check the network. If it works, the servers of `/etc/pacman.d/mirrorlist` do not answer: choose others |
| *Another installation or update is running* | Wait until the other one ends |
| *There are N GB free* | Make room. `sudo pacman --sync --clean` removes the packages that are downloaded and no longer installed |
| *Could not update /opt/...* | Somebody changed the files of that directory: `sudo git -C /opt/... status` shows them |
| A tool does not open | Open it from a terminal, to see why, and [tell it here](https://github.com/jhonf-monterog/blackarch-packages-installer/issues) |

## 6. Test

Installs everything in a clean Arch Linux container (requires Docker), updates it, uninstalls it, installs it again and
checks the result of each thing, without changing your system.

```bash
$ cd tests
$ ./test.sh
```

If everything is correct, it ends with *Everything passed*, and you can use the desktop of the container in your browser,
at <http://localhost:6080>; if not, it shows what failed. GitHub also runs it every Monday and each time that
blackarch-bootstrap or an installer changes, before the change gets to `main`.

<!-- To edit the diagram, open docs/tests.svg in https://app.diagrams.net and save it. -->
![test.sh creates the container and runs main.sh inside it, which installs everything, checks it, updates it, checks it again, uninstalls it, checks that nothing is left, installs it again, opens the desktop and checks it](docs/tests.svg)

`lint.sh` checks how the repositories are made, without installing anything: their scripts, their files and that
they fit together. GitHub also runs it on each change.

```bash
$ ./lint.sh
```

`test.sh` only opens a few BlackArch tools. To find the ones that do not open, `tools.sh` installs each one in a clean
container and opens it as the menu does, with its help when it has one, without network. You can choose tools or
categories of the menu; all of them take hours and download about 30 GB. GitHub opens all of them every Monday, in
20 parts at once, and only the ones that you write when you run it by hand (Actions > tools > Run workflow).

```bash
$ ./tools.sh expose
$ ./tools.sh code-audit
$ ./tools.sh
```

To propose a change, see [CONTRIBUTING.md](.github/CONTRIBUTING.md), and to tell about a vulnerability,
[SECURITY.md](.github/SECURITY.md).
