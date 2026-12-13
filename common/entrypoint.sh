#!/bin/sh

# Set defaults for uid and gid to not be root
if [ -z $GID ]; then GID=100;  fi
if [ -z $UID ]; then UID=1000; fi

if [ "$GID" -ne "0" ]; then
	GROUP=jdownloader
	groupadd -g $GID $GROUP
else
	GROUP=root
fi

if [ "$UID" -ne "0" ]; then
    USER=jdownloader

    # Create user without home (-M) and remove login shell
    useradd -M -s /bin/false -g $GID -u $UID $USER
else
    USER=root
    usermod -ag $GID
fi

if [ -z "$DEVICENAME" ]; then
    DEVICENAME=jd2
fi

# Set MyJDownloader credentials
CONFIG_FILE="/opt/JDownloader/cfg/org.jdownloader.api.myjdownloader.MyJDownloaderSettings.json"
if [ ! -z "$EMAIL" ] ; then
    if [ ! -f "$CONFIG_FILE" ] || [ ! -s "$CONFIG_FILE" ] ; then
        echo '{}' > "$CONFIG_FILE"
    fi

    echo "Set up settings for MyJDownloader with $EMAIL and devicename $DEVICENAME"

    CFG=$(jq -r --arg EMAIL "$EMAIL" --arg PASSWORD "$PASSWORD" --arg DEVICENAME "$DEVICENAME" '.email = $EMAIL | .password = $PASSWORD | .devicename = $DEVICENAME' "$CONFIG_FILE")
    [ ! -z "$CFG" ] && echo "$CFG" > "$CONFIG_FILE"
fi

# Extensions (e.g. folderwatch) are installed into the container, not into cfg, so they are lost
# when the container is recreated. Queue the ones listed in JD_EXTENSIONS that are missing;
# JDownloader's launcher installs them on start.
if [ -n "$JD_EXTENSIONS" ]; then
    VERSIONINFO=/opt/JDownloader/update/versioninfo/JD
    INSTALLED="$VERSIONINFO/extensions.installed.json"
    REQUESTED="$VERSIONINFO/extensions.requestedinstalls.json"
    mkdir -p "$VERSIONINFO"
    [ -s "$INSTALLED" ] || echo '[]' > "$INSTALLED"
    [ -s "$REQUESTED" ] || echo '[]' > "$REQUESTED"
    MISSING=$(echo $JD_EXTENSIONS | tr ', ' '\n\n' | grep -v '^$' | jq -R . | jq -sc --slurpfile i "$INSTALLED" '. - $i[0] | unique')
    if [ "$MISSING" != "[]" ]; then
        echo "Requesting installation of JDownloader extensions: $MISSING"
        jq -c --argjson m "$MISSING" '(. + $m) | unique' "$REQUESTED" > "$REQUESTED.tmp" && mv "$REQUESTED.tmp" "$REQUESTED"
    fi
fi

chown -R $UID:$GID /opt/JDownloader

# Sometimes this gets deleted. Just copy it every time.
cp /opt/JDownloader/sevenzip* /opt/JDownloader/libs/

su-exec ${UID}:${GID} "$@"

# Keep container alive when jd2 restarts
while sleep 3600; do :; done
