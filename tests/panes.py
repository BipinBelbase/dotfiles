"""Check pane paths using real prefix keys on a private tmux socket."""
import sys
import tempfile
from sessionizer_client import Lab


with tempfile.TemporaryDirectory(dir="/tmp") as tmp:
    lab = Lab(sys.argv[1], tmp)
    try:
        lab.start("base")
        folder = str(lab.home / "Projects/My API")

        def paths():
            return lab.inner("list-panes", "-t", "=base:", "-F", "#{pane_current_path}").splitlines()

        lab.keys("cd 'My API'", "Enter")
        lab.until(lambda: paths() == [folder], "cd")
        lab.keys("C-Space", "c")
        lab.until(lambda: lab.inner("display-message", "-p", "-t", "=base:", "#{window_index}") == "2",
                  "new window")
        lab.until(lambda: paths() == [folder], "new shell in the pane directory")
        lab.keys("C-Space", "-")
        lab.until(lambda: paths() == [folder, folder], "split here")
        lab.keys("C-Space", "k")
        lab.until(lambda: lab.inner("display-message", "-p", "-t", "=base:", "#{pane_index}") == "1",
                  "focus upper pane")
    finally:
        lab.stop()
