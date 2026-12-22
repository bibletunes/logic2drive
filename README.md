# Logic2Drive

A small macOS menu bar app that keeps Logic Pro projects in Google Drive as
zip files, and opens those zips in Logic with a double-click.

**Status: early version (0.9.3). It has been tested on one Mac with test
projects and runs on a second one with real projects since 25 Nov 2026. Read "Known limitations" and "Not yet
tested" before you rely on it.**

## Why

Google Drive for desktop (File Provider mode) cannot reliably upload Logic
Pro projects. A `.logicx` project is a package, which is a folder. On
macOS 27 we saw uploads hang with "Communication with a helper application
failed", and other Macs received an empty file or a flat "document" instead
of the project. Zip files are not affected.

So Logic2Drive makes sure Google Drive only ever sees zips, and takes care of
packing and unpacking so that nobody has to think about it.

## What it does

- **Packing:** a project in a watched folder becomes `Name.logicx.zip` once it
  is closed in Logic and has been quiet for a while (5 minutes by default).
  After the upload is confirmed, the original moves to a local backup folder
  and Drive's empty placeholder goes to the Trash. The original stays in the
  backup folder for 90 days and then goes to the Trash.
- **Names:** every zip gets a name that also arrives on a Synology through
  Cloud Sync and over SMB. A project called `A / B` in the Finder is stored
  as `A : B`; Drive keeps the colon, and Cloud Sync never transfers such a
  file (seen 25 Nov 2026: one project sat in Drive for six weeks and never
  reached the NAS). So `:` and `/` become `-` (`A / B` turns into `A - B`),
  as do `\ * " < > ? |`. Control characters, line breaks and the private-use
  characters left behind by old SMB copies (U+F000 to U+F8FF) are removed,
  as are spaces at both ends, dots at the end and a dot at the start.
  Accented letters are stored composed (NFC). Names are cut to 120 bytes, so
  that even a "Stand" zip stays below 200 bytes. An empty result becomes
  `Ohne Namen`. Everything else stays, including umlauts, emoji, dashes and
  double spaces. The zip and the top folder inside it carry the same safe
  name; nothing inside the project is ever renamed. When a name was adjusted,
  Logic2Drive says so once (`Name angepasst: old -> new`). If the safe name
  is already taken by another zip, nothing is overwritten and the usual
  "Stand" version is placed next to it.
- **Existing zips with an unsafe name:** opening one shows a notice, and the
  working copy already has the safe name. When the project is put back, the
  zip itself is renamed (so that it stays the same file in Drive) and then
  replaced. If another zip already has that name, the renamed one gets a
  counter, `Name (2).logicx.zip`. A project that is closed unchanged keeps
  its zip as it is. The lock file is named after the zip as it is in Drive
  and moves with it, so that Macs on older versions keep seeing it.
- **Zips that hold Drive's package archive:** Drive stores a package that was
  uploaded unpacked as a tar file (`Name.logicx.pkgf`). On other Macs this
  shows up as a single file `Name.logicx`, and compressing that file in
  Finder gives a zip without a project folder. Logic2Drive unpacks the tar
  from such a zip and opens the project. When the project is closed, the zip
  is repacked with a proper project folder, even if nothing was changed.
- **Which projects:** every project whose upload hangs, and every project
  that was worked on at this Mac (its upload was seen here, or it was seen
  open in Logic and saved since). With "Pack unpacked projects
  automatically" switched on (the default since 0.9.0), also every other
  package that is fully on this Mac, uploaded, unchanged for a while and not
  open in Logic (see "Unpacked projects" below). With the switch off,
  projects that are already in the cloud and are merely downloaded here are
  left alone.
- **Waiting for Drive before cleaning up (0.9.1):** after the zip's upload
  is confirmed, the original package moves to the backup folder. If Drive is
  itself still uploading that package, Logic2Drive waits until Drive is done
  plus 30 seconds, but no longer than 30 minutes (see below). Taking the package away in
  mid-upload made Drive report "Upload finished before it could be
  cancelled" and "Unsynced items" (seen on macOS 14, where Drive uploads
  packages normally). The exception is the stuck upload this app exists
  for: Drive then puts an empty file under the original name next to the
  renamed folder ("Name 2.logicx") and reports "uploading" for ever. There
  is nothing to wait for, so the original is moved away at once.
- **A limit for that wait (0.9.3):** on a studio Mac (22 Dec 2026) Drive kept
  reporting "uploading" for a package that was not renamed and had no empty
  file next to it, and nothing ever arrived in the cloud. Logic2Drive waited
  for ever and said so every hour. Now it waits 30 minutes at most
  (`originalFristSekunden` in `einstellungen.json`, 1800 by default; time the
  Mac spends asleep does not count) and then moves the original to the
  backup folder. The zip is always confirmed in Drive by then. The menu shows
  how long it will still wait. The usual notification at the end adds
  that Drive did not finish and where the original is now; there are no
  hourly notices any more.
- **Renamed packages (0.9.3):** when Drive renames a package to
  "Name 2.logicx" and leaves an empty "Name.logicx", the zip gets the
  original name. This now also works if Logic2Drive was not running when it
  happened and the project was saved again afterwards: the original name is
  read from the mark macOS leaves on the package
  (`com.apple.fileprovider.before-bounce`), or recognised by the shared
  creation time.
- **Late start (0.9.3):** if the first pass after launch finds packages that
  were last changed more than 10 minutes ago (`spaetSekunden`, 600 by
  default) and have no zip yet, one notification names them and says that
  they are being packed now. This makes it noticeable that the app was
  not running during a recording. Packages that are open in Logic, that
  already have their zip next to them or that are below `Aussortiert` do not count.
- **Opening:** `Name.logicx.zip` is unpacked to `~/Music/Logic/In Arbeit` and
  opened in Logic. While it is open, a lock file `Name.logicx.inarbeit` sits
  next to the zip in Drive so that others can see it is in use.
- **Putting back:** after the project is closed in Logic and a quiet period
  (10 minutes by default), it is packed again and the zip in Drive is
  replaced. The previous zip is copied to the backup folder first and kept
  for 14 days.
- **Folders in the way:** working copies live in `~/Music/Logic/In Arbeit`,
  backups in `~/Music/Logic/Logic2Drive Sicherung`. If a file stands where
  one of these folders has to be (seen 30 Nov 2026: an alias called `Logic`
  in the Music folder), Logic2Drive switches to `~/Music/Logic2Drive` at
  launch, writes the new folders to its settings and says so once. A folder
  that is merely missing (a disk that is not connected) is not replaced.
  An error that repeats every few seconds is written to the log once and
  then again after ten minutes.
- **Conflicts:** if the zip in Drive changed in the meantime, nothing is
  overwritten. Your version is placed next to it as
  `Name – Stand <first name> dd.MM. HH.mm.logicx.zip`.

Principles: nothing is ever deleted for good. Every zip is unpacked and
compared with the original before it replaces anything. A local copy is only
cleaned up once the upload is confirmed and the project is not open in Logic.

## Unpacked projects (0.9.0)

A project saved unpacked into Google Drive is stored by Drive as a tar
archive. On the Mac that saved it, it is a normal package folder. On every
other Mac Drive first shows a folder placeholder (`Name.logicx`, link count
65535, flag "dataless") and, once it is touched, a single regular file
`Name.logicx` that holds the tar. Finder shows it as "Document", Logic cannot
open it. Logic2Drive turns both forms into `Name.logicx.zip` next to them.

- **By hand:** menu "Ungepacktes Projekt einpacken …" opens a window. Drop a
  package or such a file on it, or use "Datei auswählen …" (starts in the
  shared drives of the first Drive account). Several items can be packed one
  after the other. After success it asks whether to open the project in
  Logic now. By hand, a placeholder is downloaded first.
- **Automatically:** switch "Ungepackte Projekte automatisch einpacken" in
  Settings, on by default. In watched folders, an archive file `*.logicx`
  that is downloaded (not a placeholder), not empty and a tar is packed once
  it was last saved twelve times `stabilSekunden` ago (one hour by default),
  Drive had time to sync and Logic can be asked. The longer wait is there
  because this Mac cannot see whether the Mac that saved the project still
  has it open, and packing removes the package there as well. A package folder is packed even if it
  was never seen open in Logic here. Placeholders are never downloaded
  automatically.
- **Exceptions:** with the switch on, nothing below a folder called
  `Aussortiert` (any case) is packed automatically, also not a package whose
  upload hangs (with the switch off, the old rule applies there too). If
  `Name.logicx.zip` already exists next to an archive file or a clean
  package, the automatic way leaves it alone instead of placing a second
  "Stand" zip.
- **The original:** in a watched folder the original moves to the backup
  folder only after the upload of the zip is confirmed: a package as before,
  an archive file as `Name.logicx.tar` in the dated backup folder. It is
  never deleted. If the archive file changed after packing (size or
  modification time), it stays where it is and the job ends. Outside a
  watched folder, and for a placeholder folder that Drive delivered as
  something other than the archive file, only the zip is created and the
  original stays untouched. The new zip may be opened right away: the packing
  job keeps running and removes the original once the upload is confirmed.
  Only if the working copy is put back before that confirmation arrived does
  the packing job end, and the original stays in Drive.
- **Refused:** empty files (Drive's 0-byte stub), files that are not tar,
  archives without a project, archives or packages with symbolic links, too
  little disk space, a project open in Logic. Nothing is changed then.
- **Names:** everything after `.logicx` is dropped (`Name.logicx.pkgf`,
  `Name.logicx-Mac Studio`), then the naming rule above applies. A taken name
  gives a "Stand" zip; nothing is overwritten.

## Pack all projects now (0.9.3)

The menu item "Jetzt alle Projekte packen" searches the watched folders for
Logic packages that are completely on this Mac and have no zip next to them
yet, for example projects that were saved on the desktop and dragged into the
Drive folder days later, or packages whose upload hangs. It shows the list
and, once you confirm, packs them right away, without the quiet period and
without waiting for Drive.

- Projects that are open in Logic are skipped and named.
- Folders called `Aussortiert`, placeholders and packages that are only partly
  downloaded are left out. The switch for unpacked projects does not matter
  here. Single archive files are not included; use "Ungepacktes Projekt
  einpacken …" for those.
- The originals move to the backup folder once the upload of their zip is
  confirmed, as always. Nothing is deleted.
- One notification at the end says how many were packed, which were skipped
  and which failed (the reason is in the log).

## Install

Download `Logic2Drive.dmg` from the latest release and open it. A window
shows the app next to the Applications folder: drag the app onto the folder,
then open Logic2Drive from Applications.

If you open the app straight from that window instead, it offers to move
itself to Applications: an app that runs from the installer file (or, for the
zip, from a read-only copy that macOS makes of a freshly downloaded app)
cannot open at login or update itself. Once Logic2Drive runs from
Applications and its installer file is still mounted, it asks whether to move
the installer file to the Trash; "Keep" is remembered for that file. macOS
may ask once whether Logic2Drive may access the Downloads folder for that.

`Logic2Drive.zip` is still attached to every release, because the built-in
updater downloads it.

**Versions up to 0.9.1 no longer update themselves.** In December 2026 the
project moved on GitHub from a personal account to the `bibletunes`
organisation. GitHub redirects the old address, but the packages now carry
the new one, and the updater of those versions only accepted the old one
("Das Paket … liegt an einer unerwarteten Adresse" in the log; the automatic
check fails silently). Install 0.9.2 or later once by hand with
`Logic2Drive.dmg`; from then on updates arrive by themselves again.

On first launch a welcome
window explains where the app lives and asks you to turn on three things:

- **Watch Google Drive:** watches every Google Drive account on this Mac.
  Before turning it on, Logic2Drive shows which hanging projects it would pack
  right away.
- **Open projects with a double-click:** macOS only knows the extension
  `.zip`, so Logic2Drive becomes the default app for all zips. It opens
  `Name.logicx.zip` in Logic and hands every other zip to Archive Utility.
- **Start at login.**

Logic2Drive has no window and no Dock icon. It lives in the menu bar: a record
with a small cloud. The menu shows what it is doing and the last thing it
did.

The first time it needs to know which projects are open, macOS asks whether
Logic2Drive may control Logic Pro. Click "Allow".

Three more things live in the settings window:

- **Keep originals:** how long the original of a packed project stays in the
  local backup folder before it goes to the Trash, 30 to 180 days (default
  90). The backup cannot be turned off.
- **Turn off Varispeed before bouncing** (off by default): Logic bounces at
  the Varispeed rate if Varispeed is still on. When the Bounce dialog opens
  and the Varispeed button is lit, Logic2Drive closes the dialog, presses the
  button, opens the dialog again and posts a notification. This
  reads Logic's user interface, so macOS wants the
  Accessibility permission for Logic2Drive (System Settings > Privacy &
  Security > Accessibility). The Varispeed button must be visible in Logic's
  control bar.
- **Check bounces after export** (on by default): when a new audio file
  (MP3, WAV, AIFF, M4A) appears in a watched Drive folder while Logic is
  running, Logic2Drive reads it and posts a notification if something stands
  out: a stretch of at least 2 seconds that is 6 LU or more louder than the
  rest (typically the jingle), a stretch of at least 5 seconds that is 8 LU
  or more quieter, a pause of more than 4 seconds, clipped peaks and
  dropouts (the sound breaks off for up to 4 seconds and comes back). It
  also looks for clicks, but only writes them to the log (see below). A clean file gives no notification; every check is written to
  the log (lines starting with "Bounce-Prüfung"). If you bounce again after
  a warning and the file is clean now, it says so. The check only reads. It
  cannot change the balance between jingle and voice; that has to be fixed
  in the Logic project. Only bounces saved into a watched Drive folder are
  seen, and only files written in the last ten minutes: files that Drive
  fetches from colleagues stay untouched, because they are placeholders
  without content on this Mac.

## Languages

German, English, French, Arabic and Farsi. Logic2Drive follows the language of
the Mac and falls back to English. The German texts live in the source code
and serve as keys, the translations are in `sprachen/<language>.lproj`.
`python3 test/texte.py` checks that every language has every text.

File names Logic2Drive writes into shared folders (`… – Stand …`,
`.inarbeit`) and the names of its local folders are the same in every
language, so that Macs with different languages understand each other.

## Updates

Once a day Logic2Drive asks GitHub for the latest release. If there is a newer
one, it downloads `Logic2Drive.zip` and installs it as soon as no project is
in progress and none has been open in Logic for 5 minutes, then restarts
itself. While an update waits, the menu and the settings window say what it
is waiting for and count down.

An update you ask for yourself ("Check for Updates", or "Install Now" once
one is downloaded) only waits for a job that is running. A project that is
merely open in Logic does not hold it back: the list of projects seen in
Logic is carried over the restart, so the app still knows which Drive
projects were worked on at this Mac.

"Install updates automatically" in the settings window turns the automatic
part off; the menu then only points to the new version.

An update is only installed if its code signature is valid **and** comes from
the same Developer ID team as the running app. Someone who merely takes over
the GitHub account cannot push an update that way. A build without a
Developer ID (ad hoc signed) never installs updates on its own.

## Build

```bash
zsh -f bauen.sh                      # builds build/Logic2Drive.app (arm64 + x86_64, macOS 13+)
zsh -f bauen.sh --dmg                # also creates build/Logic2Drive.dmg, not notarized (to look at the window)
zsh -f bauen.sh --veroeffentlichen   # notarizes the app, creates build/Logic2Drive.zip and build/Logic2Drive.dmg
```

The installer window is laid out in two steps. The Finder sets the icon
positions and the background picture (a Finder window or tab opens for two
seconds; the first time macOS asks whether the terminal may control the
Finder). Size and look of the window are then written by `dmg-fenster.py`,
because the Finder would store the state of whatever window it showed the
volume in: with "Prefer tabs: Always" that is someone's large browser window
with its sidebar. The checked `.DS_Store` is put back without the Finder
seeing the volume, since the Finder was seen rewriting it on eject with the
state of an earlier window. No volume called "Logic2Drive" may be mounted
while building.

No Xcode project is needed, only the command line tools. The version number
lives in `VERSION`.

The app is signed with a "Developer ID Application" identity if the keychain
has one, otherwise ad hoc. `LOGIC2DRIVE_SIGNATUR` picks a specific identity,
`-` forces ad hoc. For `--veroeffentlichen` the notarization credentials must
be stored in the keychain (`xcrun notarytool store-credentials`). The profile
is called `logic-helfer-notar`, the project's former name, unless
`LOGIC2DRIVE_NOTAR` names another one.

If you fork this project and want updates from your own releases, change the
repository address in `update.swift` and `main.swift` and sign with your own
Developer ID.

Source files: `main.swift` (workflow and menu), `willkommen.swift` (welcome
window), `einstellungen.swift` (settings window), `einpacken.swift` (window
"Ungepacktes Projekt einpacken"), `varispeed.swift` (Varispeed guard), `pruefung.swift` (audio
measurements for the bounce check), `bouncewache.swift` (notices new bounces and words the notification), `zeichen.swift` (menu bar
icon and app icon), `update.swift` (updates), `texte.swift` (languages). Identifiers and comments are in German.

| Call | Effect |
|---|---|
| no argument | menu bar app |
| `--lauf` | runs without a user interface, for tests |
| `--oeffne <zip> [--trotzdem]` | hands a zip to the running app |
| `--trocken <folder …>` | only lists which projects it would pack |
| `--packe-ungepackt <path>` | packs an unpacked project by hand, without the window; line 1 is `OK <zip>` or `FEHLER <reason>` (exit 0/1). If the app is running, only the zip is created |
| `--packe-alle [--ja]` | "Pack all projects now" without the menu. Alone it only lists: `GEFUNDEN <n>`, then `PAKET <path>` and `OFFEN <name>` lines. With `--ja` it packs and prints `GEPACKT <n>`, then `ZIP <path>`, `OFFEN <name>` and `FEHLER <name>: <reason>` lines (exit 1 if anything failed). If the app is running, only the zips are created |
| `--einpacken-bild <file.png> [hell\|dunkel]` | renders the "Ungepacktes Projekt einpacken" window as an image |
| `--status` | jobs in progress as JSON |
| `--zuletzt` | the "last thing done" line of the menu |
| `--pruefe <audio file>` | runs the bounce check on one file and prints the findings |
| `--pruefe-text <audio file>` | prints the notification the check would post (empty if nothing stands out) |
| `--update-suchen` | asks for a newer version, changes nothing |
| `--version` | version number |

Data lives in `~/Library/Application Support/Logic2Drive`
(`einstellungen.json`, `auftraege.json`, `protokoll.log`).
`LOGIC2DRIVE_DATEN` moves that folder, `LOGIC2DRIVE_STILL=1` suppresses
notifications, `LOGIC2DRIVE_SPRACHE=de|en|fr|ar|fa` forces a language,
`LOGIC2DRIVE_UNGEPACKT_AUTO=0|1` overrides the switch for unpacked projects
(for tests).

Two more variables exist only for the tests and change nothing when they are
not set. `LOGIC2DRIVE_TEST_UPLOAD=<folder>` replaces what Drive reports about
a file: if `<folder>/<file name>` exists, its first line (`hoch`, `laedt` or
`fehler <text>`) counts. `LOGIC2DRIVE_TEST_LOGIC_OFFEN="Name A,Name B"` names
the projects that count as open in Logic (empty: none), and Logic is not
asked. Never set them for the app you work with: a false `hoch` would let
originals move away before their zip is in the cloud.

## Tests

```bash
zsh -f test/update.sh <work folder>   # updater, about 3 minutes, needs a Developer ID
python3 test/texte.py                 # translations complete?
zsh -f test/namen.sh <work folder>    # naming rule, about 2 minutes, no Drive, no Logic
zsh -f test/ungepackt.sh <work folder>   # unpacked projects, about 1 minute, no Drive, no Logic
zsh -f test/ungepackt-drive.sh <work folder>   # unpacked projects in real Drive, about 15 minutes, opens Logic
zsh -f test/bounce-nachtraeglich.sh <template.logicx> <work folder>   # renamed packages found late, about 1 minute, no Drive, no Logic
zsh -f test/original-haengt.sh <template.logicx> <work folder>   # original stuck in upload, late start, about 4 minutes, no Drive, no Logic
zsh -f test/alle-packen.sh <template.logicx> <work folder>   # pack all projects now, about 2 minutes, no Drive, no Logic
zsh -f test/pruefung.sh               # bounce check on generated audio, needs ffmpeg
zsh -f test/installation.sh <work folder>   # installer file, about 3 minutes, no Logic
zsh -f test/starten.sh                # the full run, see below
```

**Careful with the full run:** it opens and closes Logic Pro and works in a
real Google Drive folder, `Logic2Drive-Test` in "My Drive" of the first
account it finds (`LOGIC2DRIVE_TESTORDNER` picks another folder). It stops
if Logic is already running and takes about 30 minutes. One test places a
test project in iCloud Drive for about two minutes, because that is the only
place where a project that the cloud uploads normally can be tested. The
tests compare German output and set `LOGIC2DRIVE_SPRACHE=de` themselves.

Two things make the full run fail for reasons that have nothing to do with
the code. Somebody has to be at the Mac for both:

- Logic's own start-up dialogs. If Logic opens with a modal dialog (for
  example "The previous audio interface is not available"), it accepts the
  first project and silently ignores every further one until the dialog is
  confirmed.
- The first time a freshly signed build is launched through Launch Services,
  macOS asks whether it may control Logic Pro. Until that is allowed, the
  test that starts the app with a double-click times out.

## Known limitations

- **Conflicts are only detected on the local copy of Drive**, not in the
  cloud. After launch, wake or the network coming back, Logic2Drive waits
  3 minutes before it replaces anything. That lowers the risk but does not
  remove it.
- **Do not count on Drive's version history.** In a shared drive we saw only
  the new version after a zip was replaced, twice. That is why Logic2Drive keeps the
  replaced zip locally for 14 days, but only on the Mac that replaced it.
- Opening a project and letting Logic save it replaces the zip in Drive, even
  if you changed nothing on purpose.
- If a second Mac downloads a freshly saved project and opens it in Logic
  within ten minutes, both Macs pack it. A second "Stand" zip then appears
  next to the first.
- Logic2Drive remembers which projects were worked on here only in memory. If
  it restarts between saving and packing, a project that the cloud uploaded
  normally stays unpacked.
- If Logic shows a modal dialog and ignores a project it was asked to open,
  Logic2Drive cannot tell. The project stays checked out, and after a while a
  notification says it was never seen open.
- A crash at the moment of replacing produces a superfluous "Stand" version
  on the next start.
- If a zip contains several projects, only the first is opened.
- Projects in folder format whose audio lives next to the project are not
  packed with it.
- Packing, downloading and checksums run in one queue. A large project blocks
  the other jobs for that time.
- External commands and Drive downloads have no time limit. If a step hangs
  for more than 30 minutes, there is only a warning.
- Time limits depend on the system clock.
- Single folders can only be chosen in `einstellungen.json`, the settings window only
  knows "all of Google Drive".

## Not yet tested

- The installer window (0.7) on a Mac with default Finder settings, where it
  opens as its own 600 by 400 window without a sidebar. It was only seen on a
  Mac with "Prefer tabs: Always", where the Finder shows the volume as a tab
  of an existing window: background, arrow and icon positions are right
  there. The window size is written by `dmg-fenster.py` and read back, but
  not seen.
- Installing from a downloaded installer file. `test/installation.sh` passes
  (16 of 16) with a test build under its own bundle identifier and a test
  folder standing in for Applications: the app finds its mounted installer
  file, ejects it and moves it to the Trash, remembers "Keep", and moves
  itself to Applications when started from the installer window. In that
  test the two questions are answered through `LOGIC2DRIVE_HINWEIS` and are
  not shown. Not yet seen: the questions on screen, a quarantined download
  (where macOS runs the app from a read-only copy), and the permission macOS
  asks for before a file in Downloads can be moved to the Trash.
- Opening a zip that holds Drive's package archive (0.7.1) in a real Drive
  folder. Checked with a copy of the zip it was reported for and with test
  T42, both in a local folder with Logic; T42 has not yet been part of a
  full run in Drive.
- The naming rule (0.6.8) beyond the Mac. In the full run in a real Drive
  folder all its tests passed (T33 to T41): Drive's local folder keeps the
  composed umlaut, accepts a project with a trailing space, and a zip that is
  renamed when put back keeps its Drive file ID (read from
  `com.google.drivefs.item-id#S`). Not checked: the title as Drive stores it
  on the server, and the arrival of such a zip on a Synology. File names are
  written with `rename(2)`, because Foundation stores umlauts decomposed even
  when the text is composed (measured 25 Nov 2026).
- The full test run without a failure. With 0.6.8 it ran in "My Drive":
  144 of 147. Two failures were one test (T13, a second project "Name 7" next
  to "Name"): Drive created the empty placeholder of the first project within
  two seconds of the second one arriving, and since both test projects are
  copies of the same template with the same date, the second was taken for a
  renamed first. Run alone three times afterwards, T13 passed each time. The
  third failure was a check in the new T41 that compared a whole project
  while Logic had it open; the check was corrected and T41 then passed alone.
  With 0.6 the full run was in a shared drive:
  98 of 99, and the one failure was Logic sitting in its "audio interface not
  available" dialog (see Tests). The run before that, unattended, stopped at
  73 of 99 for the same reason.
- Updates in every situation. The updater is tested with a local stand-in
  for the release (17 of 17), the running menu bar app updated itself through
  "Check for Updates", and a second Mac went from 0.6.2 to 0.6.3 by itself.
  With a test copy under its own bundle identifier (0.6.7): an automatic
  update waits and names the open Logic project, a manual one installs at
  once and carries the Logic sightings over. Not yet seen: the countdown
  after Logic is closed, an update that waits for a running job, and the
  "Install Now" button being clicked (only rendered).
- The Varispeed guard inside the installed app, and an actual bounce after
  it. Its logic was run through `--varispeed selbsttest`, which switches
  Varispeed on, opens the Bounce dialog, lets the guard act and puts
  everything back: against Logic Pro 13.0 on one Mac and Logic Pro 12.4 on
  another, both with the German interface. Logic 12.4 has no
  `controlBar/varispeedButton` identifier. A press on the button does not
  count while the dialog is open: sometimes Logic 12.4 ignores it, and once
  (26 Nov 2026) the button showed "off" afterwards and the bounce still came
  out at the Varispeed rate. Since 0.7.2 the guard therefore always closes
  the dialog, turns Varispeed off and opens the dialog again, in every Logic
  version. That path ran on Logic 12.4 in real use on 25 Nov 2026 and on
  Logic 13 through the self-test; it was not run again on Logic 13 after the
  change in 0.7.2. Not tested: other languages, several open
  projects, and the other bounce and export commands (only "Bounce Project or
  Section" is watched). The guard writes what it sees to the log (lines
  starting with "Varispeed-Wache").
- The bounce check (0.8.0) after a real bounce out of Logic. What ran: the
  measurements against generated audio (`test/pruefung.sh`, 38 of 38) and
  against real bounces (integrated loudness within 0.1 LU of ffmpeg; the
  eight stories with a jingle 7 to 8 LU too loud are all reported, the three
  without are not); the watcher in a test folder with copied files (a fresh
  file is checked, an old one is not, a file deleted before the check is
  skipped, PCM plus MP3 of one bounce give one notification, a clean
  re-bounce after a warning says so, nothing happens while Logic is not
  running). Not seen: Logic itself writing the file, Drive placeholders
  being skipped (the rule is in the code, no placeholder was at hand), and
  the notification on screen. Clicks are not in the notification: a first
  version reported 13 "possible clicks" in 104 clean files, and a stricter
  one (impulses one millisecond wide, no hard word onsets after a pause)
  reported none in 115 clean files but 10 in the faulty exports described
  below. Someone listened to all 23 places and heard no click in any of
  them. The search still runs and writes what it finds to the log; of clicks put
  into real speech on purpose it finds 85 % in WAV and 54 % in MP3. Dropouts
  were tuned on real faults: WAV exports of one season in which the sound
  breaks off for 1.0 or 1.9 seconds on a 16-second grid. The check reports
  0, 0, 26, 1, 1, 13 and 10 dropouts for seven of those files, which matches
  what the radio station that received them described, except for one file
  where they heard a few and the check finds none. A dropout needs sound on
  both sides; one that starts or ends in a pause is not found. Clipping
  inside an MP3 is only found when it is heavy: Apple's decoder caps at
  full scale and the encoder rounds the flat tops away.
  Music with drums was only tested with a generated beat.
- The folder check of 0.8.1 with a real Finder alias and with a job that is
  already stuck: it ran in a test folder with a plain file in the way (the
  app switched folders and said so once, also after a restart), with
  nothing in the way, with a missing volume, with the fallback blocked too,
  with a symbolic link to a folder and with only the backup folder blocked.
  The quieter log was not run.
- Waiting for Drive before cleaning up (0.9.1). The full test
  (`test/starten.sh`) ran on 2026-12-09 on macOS 27: 148 of 151 checks
  passed, the other three were T30, which still expected the rule from
  before 0.9.0 and has been adapted (T30 and the new T30b then passed, 7 of
  7, in a run of their own). On that Mac Drive gets stuck on every new
  package, so the test covers the exception, not the waiting; the first
  form of 0.9.1 without the exception left every original in the Drive
  folder there. The waiting was seen once: 48 seconds until Drive renamed
  the folder, then the 30 seconds of rest. Whether the Drive messages are gone on a Mac where
  Drive uploads packages normally has not been seen.
- The changes of 0.9.3 with real Drive and real Logic. `test/original-haengt.sh`
  (20 of 20), `test/alle-packen.sh` (22 of 22) and
  `test/bounce-nachtraeglich.sh` (5 of 5) pass in local folders, where the
  answers of Drive and Logic are simulated. Not seen: what Drive does and
  which messages it shows when a package it claims to be uploading is moved
  away after the limit; a really large original on a slow line that needs
  more than 30 minutes (it is moved away too, the zip is in Drive by then);
  sleep during the wait; the menu item, its question and the notifications on
  screen.
- Unpacked projects (0.9.0). `test/ungepackt.sh` passes (55 of 55) in a
  local folder, also with a real 100 MB archive file from Drive.
  `test/ungepackt-drive.sh` ran once in real Google Drive with Logic
  (2026-12-01, macOS 27): an archive file is packed automatically and moves
  to the backup folder after the upload is confirmed; a freshly saved one
  waits; packing by hand, opening the new zip at once, the archive file
  moving away while the project is open, and putting the changed project
  back all worked, with no second version. 20 of 21 checks passed; the
  last one timed out because Drive took six minutes to confirm the replaced
  zip, after which the job finished cleanly. Not seen: packing a package
  that Drive reports as cleanly uploaded and that was never open here (on
  the test Mac Drive never reports a new package as uploaded, so the old
  rule packed it); a real placeholder being downloaded by hand; the window
  with real drag and drop and the open panel (only rendered); and what
  Drive on the Mac that saved the package does once another Mac moves the
  archive file away. On a Mac where Drive uploads packages normally, every
  Mac that has the package as a folder may now pack it.
- The welcome window on a fresh Mac, and on a Mac without Google Drive.
- The French, Arabic and Farsi translations have not been read by native
  speakers. Right-to-left layout has only been looked at as a rendered image.
- A Mac on which Drive uploads packages normally (seen on macOS 14). Packing
  such projects has only been tested with iCloud Drive.
- Sleep and network loss during packing (handled in code, not tested for
  real).
- Macs with hidden file extensions, other macOS and Logic versions, large
  projects in day-to-day use, two people on the same project.

## Credits

Built by Joshua Nilles on behalf of [bibletunes gGmbH](https://bibletunes.com),
where Logic projects travel between several Macs through Google Drive every
week.

## License

MIT, see [LICENSE](LICENSE).
