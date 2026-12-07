#!/bin/bash
set -o errexit
set -o nounset

DEBUG=true

SCRIPTDIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPTDIR/load_config.sh"

if [ $# -ne 1 ]; then
  echo "ERROR: Usage: $0 <sitename>"
  exit 10
fi

SITENAME=$(echo "$1" | tr -d ' ')
DBNAME=${SITENAME//\./_}
DBNAME=${DBNAME//\-/_}
VHOST="/etc/apache2/sites-available/$SITENAME.conf"

# only allow root to run this script - because of special sudo rights and permissions
if [[ "$USER" != "root" ]]; then
  echo "ERROR: Run with sudo or as root"
  exit 10
fi


validate_sitename "$SITENAME"
check_existence_delete
delete_vhost
delete_dirs
delete_db "$DBNAME"
# TODO, also remove possible ServerAlias domains from the hosts file? Or do that from web?
remove_from_hosts "$SITENAME"
remove_from_crontab
remove_from_sites "$SITENAME"
