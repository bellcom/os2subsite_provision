# Shared loader for the provisioning entry scripts.
# Deployment files live beside the package, outside Composer's install directory.
readonly SCRIPTDIR
readonly CONFIGDIR="$(dirname "$SCRIPTDIR")/os2subsites_provision_config"

if [ ! -f "$CONFIGDIR/config.sh" ] || [ ! -r "$CONFIGDIR/config.sh" ]; then
  echo "ERROR: Configuration is missing or unreadable: $CONFIGDIR/config.sh" >&2
  exit 10
fi
source "$CONFIGDIR/config.sh"

ADMINPASS_FILE="${ADMINPASS_FILE:-$CONFIGDIR/.admin_password.txt}"
VHOSTTEMPLATE="${VHOSTTEMPLATE:-$CONFIGDIR/vhost-template.txt}"

if [ -e "$CONFIGDIR/local_function.sh" ]; then
  if [ ! -f "$CONFIGDIR/local_function.sh" ] || [ ! -r "$CONFIGDIR/local_function.sh" ]; then
    echo "ERROR: Local functions are unreadable: $CONFIGDIR/local_function.sh" >&2
    exit 10
  fi
  source "$CONFIGDIR/local_function.sh"
fi

source "$SCRIPTDIR/functions.sh"
