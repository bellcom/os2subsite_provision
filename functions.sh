debug() {
  if [[ "$DEBUG" == true ]]; then
    echo "DEBUG: $1"
  fi
}

validate_sitename() {
  local SITENAME="$1"
  debug "Checking site name ($SITENAME)"
  if [[ ! $SITENAME =~ (([a-zA-Z](-?[a-zA-Z0-9])*)\.)*[a-zA-Z](-?[a-zA-Z0-9])+\.[a-zA-Z]{2,}$ ]]; then
    echo "ERROR: Domain not valid"
    exit 10
  fi
}

validate_domainname() {
  local DOMAIN="$1"
  debug "Checking domain name ($DOMAIN)"
  if [[ ! $DOMAIN =~ (([a-zA-Z](-?[a-zA-Z0-9])*)\.)*[a-zA-Z](-?[a-zA-Z0-9])+\.[a-zA-Z]{2,}$ ]]; then
    echo "ERROR: Domain not valid"
    exit 10
  fi
}

validate_email() {
  local EMAIL="$1"
  debug "Checking email address ($EMAIL)"
  if [[ ! "$EMAIL" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,4}$ ]]
  then
    echo "ERROR: Email $EMAIL not valid"
    exit 10
  fi
}

check_existence_create() {
  debug "Checking if site already exists ($SITENAME)"
  # Check if site dir already exists
  if [ -d "$MULTISITE/sites/$SITENAME" ]
  then
    echo "ERROR: Sitedir, $MULTISITE/sites/$SITENAME already exists"
    exit 10
  fi

  # Check if site vhost alias already exists
  if [ -f "$VHOST" ]
  then
    echo "ERROR: Vhost, $VHOST already exists"
    exit 10
  fi

  # Check if database already exists
  if [ -d "$DBDIR/$DBNAME" ]
  then
    echo "ERROR: Database, $DBDIR/$DBNAME already exists"
    exit 10
  fi

  # Check if database user already exists
  local DBNAME=${SITENAME//\./_}
  local DBNAME=${DBNAME//\-/_}
  DBUSER=$(echo "$DBNAME" | cut -c 1-16)
  EXISTS=$(mysql -ss mysql -e "SELECT EXISTS(SELECT 1 FROM mysql.user WHERE user = \"$DBUSER\");")

  if [ $EXISTS -ne 0 ]
  then
    echo "ERROR: Database user, $DBUSER already exists"
    exit 10
  fi
}

check_existence_delete() {
  debug "Checking if site exists ($SITENAME)"
  # Check if site dir already exists
  if [ ! -d "$MULTISITE/sites/$SITENAME" ]
  then
    echo "ERROR: Sitedir, $MULTISITE/sites/$SITENAME doesn't exists"
    exit 10
  fi

  # Check if site vhost alias already exists
  if [ ! -f "$VHOST" ]
  then
    echo "ERROR: Vhost, $VHOST doesn't exists"
    exit 10
  fi

  # Check if database already exists
  if [ ! -d "$DBDIR/$DBNAME" ]
  then
    echo "ERROR: Database, $DBDIR/$DBNAME doesn't exists"
    exit 10
  fi
}

check_existence_add() {
  debug "Checking if site exists ($SITENAME)"
  # Check if site dir already exists
  if [ ! -d "$MULTISITE/sites/$SITENAME" ]
  then
    echo "ERROR: Sitedir, $MULTISITE/sites/$SITENAME doesn't exists"
    exit 10
  fi

  # Check if site vhost exists
  if [ ! -f "$VHOST" ]
  then
    echo "ERROR: Vhost, $VHOST doesn't exists"
    exit 10
  fi

  debug "Checking if the new domain already exists ($NEWDOMAIN)"
  # Check if new domain already exists
  egrep -q "ServerName $NEWDOMAIN" /etc/apache2/sites-enabled/* && EXISTSSERVERNAME=$? || EXISTSSERVERNAME=$?
  egrep -q "ServerAlias $NEWDOMAIN" /etc/apache2/sites-enabled/* && EXISTSSERVERALIAS=$? || EXISTSSERVERALIAS=$?
  if [[ "$EXISTSSERVERALIAS" -eq 0 || $EXISTSSERVERNAME -eq 0 ]]
  then
    echo "ERROR: Domain, $NEWDOMAIN already exists in a vhost"
    exit 10
  fi
}


check_existence_remove() {
  debug "Checking if site exists ($SITENAME)"
  # Check if site dir already exists
  if [ ! -d "$MULTISITE/sites/$SITENAME" ]
  then
    echo "ERROR: Sitedir, $MULTISITE/sites/$SITENAME doesn't exists"
    exit 10
  fi

  # Check if site vhost exists
  if [ ! -f "$VHOST" ]
  then
    echo "ERROR: Vhost, $VHOST doesn't exists"
    exit 10
  fi

  debug "Checking if the domain exists ($REMOVEDOMAIN)"
  # Check if new domain exists
  EXISTSSERVERALIAS=$(egrep -c "ServerAlias $REMOVEDOMAIN" "/etc/apache2/sites-enabled/$SITENAME" || true)
  if [[ "$EXISTSSERVERALIAS" -eq 0 ]]
  then
    echo "ERROR: Vhost, $REMOVEDOMAIN doesn't exists in the vhost for $SITENAME"
    exit 10
  fi
}

add_to_hosts() {
  local DOMAIN="$1"
  debug "Adding $DOMAIN to /etc/hosts"
  echo "$SERVERIP $DOMAIN" >> /etc/hosts
}

remove_from_hosts() {
  local DOMAIN="$1"
# TODO, also remove all ServerAlias lines?
  debug "Removing $DOMAIN from /etc/hosts"
  sed -i "/$SERVERIP $DOMAIN/d" /etc/hosts
}

remove_from_sites() {
  local DOMAIN="$1"
  debug "Removing $DOMAIN from $SITESFILE"
  sed -i "/'$DOMAIN'/d" $SITESFILE
}

create_db() {
  local DBNAME=$1
  DBUSER=$(echo "$DBNAME" | cut -c 1-16)
  debug "Creating database ($DBNAME) and database user ($DBUSER)"
  # check for pwgen
  command -v pwgen >/dev/null 2>&1 || { echo >&2 "ERROR: pwgen is required but not installed. Aborting."; exit 20; }
  DBPASS=$(pwgen -s 10 1)
  # this requires a /root/.my.cnf with password set
  /usr/bin/mysql -u root -e "CREATE DATABASE $DBNAME;"
  /usr/bin/mysql -u root -e "GRANT ALL ON $1.* TO $DBUSER@localhost IDENTIFIED BY \"$DBPASS\"";
}

create_dirs() {
  debug "Creating dirs"
  TMPDIR="$TMPDIRBASE/$SITENAME"
  LOGDIR="$LOGDIRBASE/$SITENAME"
  SESSIONDIR="$SESSIONDIRBASE/$SITENAME"
  mkdir -p "$TMPDIR"
  mkdir -p "$LOGDIR"
  mkdir -p "$SESSIONDIR"
  chown -R www-data: "$TMPDIR"
  chown -R www-data: "$LOGDIR"
  chown -R www-data: "$SESSIONDIR"
  if [ -n "$(type -t ${FUNCNAME[0]}_local)" ] && [ "$(type -t  ${FUNCNAME[0]}_local)" = function ]; then
   ${FUNCNAME[0]}_local
  fi
}

create_vhost() {
  debug "Adding and enabling $SITENAME vhost"
  cp "$VHOSTTEMPLATE" "/etc/apache2/sites-available/$SITENAME.conf"
  perl -p -i -e "s~\[basedir\]~$BASEDIR~g" "/etc/apache2/sites-available/$SITENAME.conf"
  perl -p -i -e "s/\[domain\]/$SITENAME/g" "/etc/apache2/sites-available/$SITENAME.conf"
  #a2ensite "$SITENAME" >/dev/null
  ln -s /etc/apache2/sites-available/$SITENAME.conf /etc/apache2/sites-enabled/$SITENAME.conf
  debug "Reloading Apache2..."
  if [ -f /etc/init.d/apache2 ]; then
    /etc/init.d/apache2 reload >/dev/null
  else
    apachectl graceful
  fi

  debug "Done!"
}

load_create_config() {
  if [ ! -f "$ADMINPASS_FILE" ] || [ ! -r "$ADMINPASS_FILE" ] || [ ! -s "$ADMINPASS_FILE" ]; then
    echo "ERROR: Administrator password file is missing, unreadable, or empty: $ADMINPASS_FILE" >&2
    return 10
  fi
  if [ ! -f "$VHOSTTEMPLATE" ] || [ ! -r "$VHOSTTEMPLATE" ]; then
    echo "ERROR: Vhost template is missing or unreadable: $VHOSTTEMPLATE" >&2
    return 10
  fi
  ADMINPASS=$(cat "$ADMINPASS_FILE")
}

validate_db_dump() {
  if [ -z "${DB_DUMP_PATH:-}" ]; then
    echo "ERROR: Base database dump path is missing. Configure base_subsite_db_dump_path in settings.php." >&2
    return 10
  fi
  if [ ! -f "$DB_DUMP_PATH" ]; then
    echo "ERROR: Base database dump is missing. Expected file: $DB_DUMP_PATH" >&2
    return 10
  fi
  if [ ! -r "$DB_DUMP_PATH" ]; then
    echo "ERROR: Base database dump cannot be read. Expected file: $DB_DUMP_PATH" >&2
    return 10
  fi
}

install_drupal() {
  validate_db_dump
  debug "Installing Drupal ($SITENAME) from $DB_DUMP_PATH"
  local CONFIG_DIR="$BASEDIR/config/$SITENAME/sync"
  mkdir -p "$MULTISITE/sites/$SITENAME" "$CONFIG_DIR"
  cp "$MULTISITE/sites/default/default.settings.php" "$MULTISITE/sites/$SITENAME/settings.php"

  echo "\$settings['config_sync_directory'] = \"$CONFIG_DIR\";" >> "$MULTISITE/sites/$SITENAME/settings.php"
  echo "\$settings['file_temp_path'] = \"$TMPDIR\";" >> "$MULTISITE/sites/$SITENAME/settings.php"

  $DRUSH -y -r "$MULTISITE" site-install minimal --locale=da --db-url="mysql://$DBUSER:$DBPASS@$DBHOST/$DBNAME" --sites-subdir="$SITENAME" --account-mail="$EMAIL" --site-mail="$EMAIL" --site-name="$SITENAME" --account-pass="$ADMINPASS" $INSTALL_OPTIONS
  (set -o pipefail; gunzip -c "$DB_DUMP_PATH" | $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" sql:cli)
  debug "Drupal install phase successfully finished (from dump)"
  chown -R "$APACHEUSER" "$MULTISITE/sites/$SITENAME"

  # Do some drupal setup here. Could also be done in the install profile.
  $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" config:set user.settings register admin_only
  $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" config:set system.logging error_level some
  $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" config:set system.performance css.preprocess 1
  $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" config:set system.performance js.preprocess 1
  $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" config:set system.performance cache.max.age 10800

  if [ -n "$(type -t ${FUNCNAME[0]}_local)" ] && [ "$(type -t  ${FUNCNAME[0]}_local)" = function ]; then
    ${FUNCNAME[0]}_local
  fi
}

set_permissions() {
  debug "Setting correct permissions"
  /bin/chgrp -R $APACHEUSER "$MULTISITE/sites/$SITENAME"
  /bin/chmod -R g+rwX "$MULTISITE/sites/$SITENAME"
  /bin/chmod g-w "$MULTISITE/sites/$SITENAME" "$MULTISITE/sites/$SITENAME/settings.php"
  /bin/chown -R $APACHEUSER "$TMPDIR"
  /bin/chmod -R g+rwX "$TMPDIR"
  /bin/chown -R $APACHEUSER "$BASEDIR/config"
  /bin/chmod -R g+rwX "$BASEDIR/config"

  if [ -n "$(type -t ${FUNCNAME[0]}_local)" ] && [ "$(type -t  ${FUNCNAME[0]}_local)" = function ]; then
    ${FUNCNAME[0]}_local
  fi
}

add_to_crontab() {
  debug "Adding Drupal cron.php to $APACHEUSER crontab"
  # if shuf is available, then run cron at random minutes
  if [ -x "/usr/bin/shuf" ]; then
    CRONMINUTE=$(shuf -i 0-59 -n 1)
  else
    CRONMINUTE=0
  fi
  set_crontab
}

set_crontab() {
  CRONLINE="$CRONMINUTE */2 * * * $DRUSH --root=$MULTISITE --uri=$SITENAME cron -q"
  (/usr/bin/crontab -u $APACHEUSER -l; echo "$CRONLINE") | /usr/bin/crontab -u $APACHEUSER -
}

mail_status() {
  debug "Sending statusmail ($SITENAME)"
}

add_subsiteadmin() {
  debug "Set up subsite administrator with email ($USEREMAIL)"
  local USERNAME
  USERNAME=$($DRUSH -q -r "$MULTISITE" --uri="$SITENAME" php:eval "\$users = \Drupal::entityTypeManager()->getStorage('user')->loadByProperties(['mail' => '$USEREMAIL']); if (\$users) { echo reset(\$users)->getAccountName(); }")
  if [ -n "$USERNAME" ]; then
    $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" user:password "$USERNAME" "$ADMINPASS"
  else
    USERNAME=subsiteadmin
    $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" user:create "$USERNAME" --mail="$USEREMAIL"
  fi
  $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" user:role:add subsiteadmin "$USERNAME"
  # Send single-use login link.
  $DRUSH -q -y -r "$MULTISITE" --uri="$SITENAME" php:eval "\$users = \Drupal::entityTypeManager()->getStorage('user')->loadByProperties(['mail' => '$USEREMAIL']); _user_mail_notify('password_reset', reset(\$users));"

  if [ -n "$(type -t ${FUNCNAME[0]}_local)" ] && [ "$(type -t  ${FUNCNAME[0]}_local)" = function ]; then
    ${FUNCNAME[0]}_local
  fi
}

delete_vhost() {
  debug "Disabling and deleting $SITENAME vhost"
  rm -f "/etc/apache2/sites-enabled/$SITENAME.conf"
  rm -f "/etc/apache2/sites-available/$SITENAME.conf"
  debug "Reloading Apache2"
  if [ -f /etc/init.d/apache2 ]; then
    /etc/init.d/apache2 reload >/dev/null
  else
    apachectl graceful
  fi
}

delete_db() {
  if [ -z "$1" ]; then
    echo "ERROR: delete_db called without an argument"
    exit 10
  fi
  local DBNAME=$1
  DBUSER=$(echo "$DBNAME" | cut -c 1-16)
  debug "Backing up, then deleting database ($DBNAME) and database user ($DBUSER)"
  # backup first, just in case
  #/usr/local/sbin/mysql_backup.sh "$DBNAME"
  /usr/bin/mysql -u root -e "DROP DATABASE $DBNAME;"
  /usr/bin/mysql -u root -e "DROP USER $DBUSER@localhost";
}

delete_dirs() {
  TMPDIR="$TMPDIRBASE/$SITENAME"
  LOGDIR="$LOGDIRBASE/$SITENAME"
  SESSIONDIR="$SESSIONDIRBASE/$SITENAME"
  SITEDIR="$MULTISITE/sites/$SITENAME"
  if [ -d "$TMPDIR" ]; then
    rm -rf "$TMPDIR"
  fi
  if [ -d "$LOGDIR" ]; then
    rm -rf "$LOGDIR"
  fi
  if [ -d "$SESSIONDIR" ]; then
    rm -rf "$SESSIONDIR"
  fi
  if [ -d "$SITEDIR" ]; then
    rm -rf "$SITEDIR"
  fi
  if [ -d "$BASEDIR/config/$SITENAME" ]; then
    rm -rf "$BASEDIR/config/$SITENAME"
  fi

  if [ -n "$(type -t ${FUNCNAME[0]}_local)" ] && [ "$(type -t  ${FUNCNAME[0]}_local)" = function ]; then
    ${FUNCNAME[0]}_local
  fi
}

remove_from_crontab() {
  debug "Removing Drupal cron.php from $APACHEUSER crontab ($SITENAME)"
  crontab -u $APACHEUSER -l | sed "/$SITENAME/d" | crontab -u $APACHEUSER -
}

add_to_vhost() {
  debug "Adding $NEWDOMAIN to vhost for $SITENAME"
  /usr/bin/perl -p -i -e "s/ServerName $SITENAME/ServerName $SITENAME\n    ServerAlias $NEWDOMAIN/g" "$VHOST"
  debug "Reloading Apache2"
  if [ -f /etc/init.d/apache2 ]; then
    /etc/init.d/apache2 reload >/dev/null
  else
    apachectl graceful
  fi
}

add_to_sites() {
  debug "Adding $NEWDOMAIN to sites.php"
  echo "\$sites['$NEWDOMAIN'] = '$SITENAME';" >> $SITESFILE

  if [ -n "$(type -t ${FUNCNAME[0]}_local)" ] && [ "$(type -t  ${FUNCNAME[0]}_local)" = function ]; then
    ${FUNCNAME[0]}_local
  fi
}

remove_from_vhost() {
  debug "Removing $REMOVEDOMAIN from vhost for $SITENAME"
  sed -i "/ServerAlias\ $REMOVEDOMAIN\$/d" "$VHOST"
  debug "Reloading Apache2"
  if [ -f /etc/init.d/apache2 ]; then
    /etc/init.d/apache2 reload >/dev/null
  else
    apachectl graceful
  fi
}
