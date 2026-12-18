# claude-docker has moved

This project is now **agent-docker**, developed at
https://code.videolan.org/tguillem/agent-docker.
This repository is archived and no longer updated.

To switch an existing clone:

    git remote set-url origin https://code.videolan.org/tguillem/agent-docker.git
    git fetch origin
    git log -p HEAD..origin/main    # review
    git reset --hard origin/main    # your config and extra-build.sh are untracked and kept

Then follow "Upgrading from claude-docker" in the new README: the image tag,
launchers and environment variables were renamed.
