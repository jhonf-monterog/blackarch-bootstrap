# blackarch-bootstrap

Turns a freshly installed Arch Linux into BlackArch with Openbox. Each BlackArch tool is installed the first
time you open it.

<!-- To edit the diagram, open docs/architecture.svg in https://app.diagrams.net and save it. -->
![blackarch-bootstrap runs blackarch-packages-installer and then blackarch-openbox-installer, whose configs directory holds the blackarch-config repositories as git submodules](docs/architecture.svg)

## 1. Install

As your user (it needs sudo), not as root:

```bash
$ sudo pacman --sync --refresh --sysupgrade --needed git
$ git clone https://github.com/jhonf-monterog/blackarch-bootstrap.git
$ cd blackarch-bootstrap
$ ./bootstrap.sh
```

Then reboot the computer and log in by typing your username and password.

## 2. Usage

Right-click on the desktop to open the menu. Once a tool is installed, you can also open it from a terminal by
typing its name, with `sudo` if it needs root.

![Desktop with the whole menu open and the tools of one BlackArch category, automobile](docs/menu.png)

## 3. Update

Open the menu and choose *system > update*. It replaces the configuration files, so changes made by hand are lost.

## 4. Test

Installs everything in a clean Arch Linux container (requires Docker), updates it and checks the result, without
changing your system.

```bash
$ cd tests
$ ./test.sh
```

If everything is correct, it ends with *Everything passed*, and you can use the desktop of the container in your browser,
at <http://localhost:6080>; if not, it shows what failed. GitHub also runs it every Monday and each time that
blackarch-bootstrap or an installer changes.

<!-- To edit the diagram, open docs/tests.svg in https://app.diagrams.net and save it. -->
![test.sh creates the container and runs main.sh inside it, which installs everything, checks it, updates it, checks it again, opens the desktop and checks it](docs/tests.svg)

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
