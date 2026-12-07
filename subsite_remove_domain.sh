#!/bin/bash
set -o errexit
set -o nounset

DEBUG=true

SCRIPTDIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPTDIR/load_config.sh"

if [ $# -ne 2 ]; then
  echo "ERROR: Usage: $0 <sitename> <domainname>"
  exit 10
fi

SITENAME=$(echo "$1" | tr -d ' ')
REMOVEDOMAIN=$(echo "$2" | tr -d ' ')
VHOST="/etc/apache2/sites-available/$SITENAME.conf"

# only allow root to run this script - because of special sudo rights and permissions
if [[ "$USER" != "root" ]]; then
  echo "ERROR: Run with sudo or as root"
  exit 10
fi

validate_domainname "$REMOVEDOMAIN"
check_existence_remove
remove_from_vhost
remove_from_hosts "$REMOVEDOMAIN"
remove_from_sites "$REMOVEDOMAIN"
