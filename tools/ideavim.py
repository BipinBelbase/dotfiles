"""One explicit, recoverable transaction for a regular IdeaVim file."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import stat
import sys

ROOT = Path(__file__).resolve().parents[1]
HOME = Path(os.environ["HOME"]).resolve(strict=True)
TARGET = HOME / ".ideavimrc"
STATE = HOME / ".dotfiles-ideavim"
BACKUP = STATE / "original"
RECORD = STATE / "plan.json"


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def identity(path):
    info = path.lstat()
    require(stat.S_ISREG(info.st_mode), "expected a regular file")
    return [info.st_dev, info.st_ino, info.st_mode, info.st_mtime_ns,
            hashlib.sha256(path.read_bytes()).hexdigest()]


def source_path():
    rows = (ROOT / "packages/links.txt").read_text().splitlines()
    row, = [r for r in rows if r.startswith("both|.ideavimrc|")]
    return ROOT / row.split("|")[2]


def exists(path):
    return os.path.lexists(path)


def run(action):
    require(sys.platform in ("linux", "darwin"), "unsupported platform")
    source = source_path()
    context = [1, sys.platform, str(TARGET), str(source), identity(source)]
    linked = TARGET.is_symlink() and os.readlink(TARGET) == str(source)
    if not exists(STATE):
        require(action in ("plan", "apply"), "no checkpoint")
        if linked:
            print("Already linked")
            return
        original = identity(TARGET) if exists(TARGET) else None
        if original:
            require(TARGET.lstat().st_nlink == 1, "original has other hard links")
        if action == "plan":
            if original:
                print(f"Preserve {TARGET} at {BACKUP}")
            print(f"Link {TARGET} -> {source}")
            return
        STATE.mkdir(mode=0o700)
        with RECORD.open("x") as stream:
            json.dump([context, original], stream)
            stream.flush()
            os.fsync(stream.fileno())
    else:
        info = STATE.lstat()
        require(stat.S_ISDIR(info.st_mode) and info.st_uid == os.getuid()
                and not info.st_mode & 0o077, "unsafe checkpoint directory")
        require(not RECORD.is_symlink() and RECORD.is_file(), "invalid checkpoint")
        saved, original = json.loads(RECORD.read_text())
        require(saved == context, "plan changed")
        require(original is None or (isinstance(original, list) and len(original) == 5),
                "invalid original identity")
        if exists(BACKUP):
            require(identity(BACKUP) == original, "backup changed")
        elif original:
            require(exists(TARGET) and identity(TARGET) == original, "original missing")
        if exists(TARGET) and not linked:
            require(identity(TARGET) == original, "destination changed")
        if original:
            # An interrupted transfer can leave both names on the same inode.
            path = BACKUP if exists(BACKUP) else TARGET
            both = exists(BACKUP) and exists(TARGET) and not linked
            require(path.lstat().st_nlink == (2 if both else 1),
                    "original has other hard links")
        if linked and action != "restore":
            print("Already linked")
            return
        if action == "plan":
            print(f"Checkpoint {RECORD}. Inspect original and choose resume or restore.")
            return
        require(action != "apply", "unfinished transaction, use resume or restore")

    if action == "restore":
        if linked:
            TARGET.unlink()
        if original and not exists(TARGET):
            os.link(BACKUP, TARGET)
        require(identity(TARGET) == original if original else not exists(TARGET),
                "restore verification failed")
        # Do not leave a writable alias to the restored file in the state dir.
        if original and exists(BACKUP):
            require(BACKUP.samefile(TARGET), "unexpected backup")
            BACKUP.unlink()
        print("Restored. Checkpoint retained.")
        return

    # Hard link first so a collision cannot replace an existing backup.
    if original:
        if not exists(BACKUP):
            os.link(TARGET, BACKUP)
        require(identity(BACKUP) == original, "backup verification failed")
        if exists(TARGET):
            require(identity(TARGET) == original, "original changed")
            TARGET.unlink()
    TARGET.symlink_to(source)
    require(TARGET.is_symlink() and TARGET.samefile(source), "link verification failed")
    print("Verified ~/.ideavimrc")


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("plan", "apply", "resume", "restore"):
        sys.exit("Usage: ./install.sh --ideavim plan|apply|resume|restore")
    action = sys.argv[1]
    try:
        lock_fd = os.open(HOME, os.O_RDONLY)
        try:
            fcntl.flock(lock_fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            run(action)
        finally:
            os.close(lock_fd)
    except (OSError, ValueError, TypeError) as error:
        sys.exit(f"ideavim {action} failed (exit 1): {error}. "
                 f"Backup present: {exists(BACKUP)}. Inspect {BACKUP} and {TARGET}.")


if __name__ == "__main__":
    main()
