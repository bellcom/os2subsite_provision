#!/bin/bash
set -o errexit
set -o nounset

DEBUG=true

SCRIPTDIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPTDIR/load_config.sh"

if [ $# -ne 3 ]; then
  echo "ERROR: Usage: $0 <sitename> <email> <db-dump-path>"
  exit 10
fi

SITENAME=$(echo "$1" | tr -d ' ')
USEREMAIL=$(echo "$2" | tr -d ' ')
DB_DUMP_PATH="$3"
DBNAME=${SITENAME//\./_}
DBNAME=${DBNAME//\-/_}
VHOST="/etc/apache2/sites-available/$SITENAME.conf"

# only allow root to run this script - because of special sudo rights and permissions
if [[ "$USER" != "root" ]]; then
  echo "ERROR: Run with sudo or as root"
  exit 10
fi

load_create_config
validate_sitename "$SITENAME"
validate_email "$USEREMAIL"
validate_db_dump
check_existence_create "$SITENAME"
create_db "$DBNAME"
create_dirs
create_vhost
add_to_hosts "$SITENAME"
install_drupal
set_permissions
add_to_crontab
add_subsiteadmin
