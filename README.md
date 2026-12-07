# Drupal multisite server provision scripts set.

## Requirements.
* Drupal 10 or 11
* PHP compatible with the selected Drupal core version
* Drush 12 or 13 compatible with the selected Drupal core version
* MySQL/MariaDB client, `pwgen`, and `gzip`
* Apache web server

NOTE: This solution doesn't work with NGINX web server.

## Download and install.

Composer is recommended way to get files in your drupal project.
Just use command `composer require bellcom/os2subsites_provision`.

### Composer specific settings.
For composer based stack you will need to add specific settings to composer.json file.

#### 1. Override default installed path for composer installer. 
By default `bellcom/os2subsites_provision` will be installed as `drupal-module`.
Add extra line to your `composer.json` to override default path.

Add this line
```
"scripts/os2subsites_provision": ["bellcom/os2subsites_provision"],
```
above line define path for drupal modules
```
    "extra": {
        ...
        "installer-paths": {
            ...
            "scripts/os2subsites_provision": ["bellcom/os2subsites_provision"],
            "web/modules/contrib/{$name}": ["type:drupal-module"],
            ...
        }
        ...
    }
```
To manage subsites there are drupal module that triggering server scripts.
See how to add module below.

### Allow web server run os2subsites_provision scripts.

To allow web server run scripts that will handle subsites you need to allow
apache user run this scripts with `sudo` rights without password.
To allow Apache user `www-data` run os2subsites scripts add following line
 to `/etc/sudoers.d/os2subiste_provision` file.
```
www-data   ALL=(root) NOPASSWD: /var/www/[your-project]/scripts/os2subsites_provision/subsite_add_domain.sh
www-data   ALL=(root) NOPASSWD: /var/www/[your-project]/scripts/os2subsites_provision/subsite_create.sh
www-data   ALL=(root) NOPASSWD: /var/www/[your-project]/scripts/os2subsites_provision/subsite_delete.sh
www-data   ALL=(root) NOPASSWD: /var/www/[your-project]/scripts/os2subsites_provision/subsite_remove_domain.sh
```
Restart web server after adding to apply changes.

Check article [How to run sudo command without a password](https://www.cyberciti.biz/faq/linux-unix-running-sudo-command-without-a-password/)
if you need more info or just google it.

## Drupal management module

The shared `bc_subsites` module supports Drupal 10 and 11. There is one
provisioning implementation for both versions.

For a project with `web` as its Drupal root and the scripts installed in
`scripts/os2subsites_provision`, link the module into Drupal:

```bash
mkdir -p ./web/modules/custom
cd ./web/modules/custom
ln -s ../../../scripts/os2subsites_provision/bc_subsites
```

Configure the module as described in [bc_subsites/README.md](bc_subsites/README.md),
then enable it with `drush en bc_subsites`.

Keep deployment files in `os2subsites_provision_config`, beside the package:

```text
scripts/
├── os2subsites_provision/          # Composer-managed code and examples
└── os2subsites_provision_config/   # Persistent deployment files
    ├── config.sh
    ├── .admin_password.txt
    ├── vhost-template.txt
    └── local_function.sh          # Optional
```

For a new installation, copy `config.sh_SKEL` into the external directory as
`config.sh` and copy the supplied `vhost-template.txt` there as a starting point.
Create `.admin_password.txt` there and customize the configuration and template.
For an existing installation, preserve the current files as described below.

All entry scripts load the external files directly, independently of the current
working directory. `SCRIPTDIR` and `CONFIGDIR` are set by the loader; do not set
them in `config.sh`. Password and template paths use `CONFIGDIR`:

```bash
ADMINPASS_FILE="$CONFIGDIR/.admin_password.txt"
VHOSTTEMPLATE="$CONFIGDIR/vhost-template.txt"
```

The password is read only when creating a subsite. Other operations do not require
the password file or vhost template. Keep the configuration and local functions
under deployment control and not writable by the web server user, since the
scripts source them while running as root. The password file should be readable
only by the provisioning user.

To extend installation, copy [local_function.sh_SKEL](local_function.sh_SKEL) to
`os2subsites_provision_config/local_function.sh` and customize it. Preserve any
existing `local_function.sh` rather than replacing it with the example. This file
is optional and is never created automatically.

The example defines `install_drupal_local()` and includes a commented-out command
for optionally uninstalling Update. The hook runs after the database import and standard configuration,
before permissions, cron and administrator setup. It can use the provisioning
variables such as `DRUSH`, `MULTISITE` and `SITENAME`. A failed local hook stops
provisioning unless the hook explicitly handles that failure.

Other supported hooks are `create_dirs_local()`, `set_permissions_local()`,
`add_subsiteadmin_local()`, `delete_dirs_local()`, and `add_to_sites_local()`.
Each runs at the end of its corresponding step; define only the hooks you need.

The external directory can be a symlink to persistent storage if releases replace
the entire project directory. Keep these files outside the web root and include
them in deployment backups. No Composer restore hooks are needed.

Adjust the paths, database settings and Apache user in `config.sh`.
Set `DRUSH` to the project's Drush executable. No `DRUPAL` version setting is
needed. Subsites are created from the compressed database dump configured in
`settings.php` as `$config['bc_subsites.settings']['base_subsite_db_dump_path']`.
The create form keeps this as its single installation option. On submission, a
missing dump produces a form error showing the expected path.

The module passes the dump path to the creation script as a required argument:

```bash
subsite_create.sh <sitename> <email> <db-dump-path>
```

Provisioning uses Drupal’s `minimal` profile to initialize the site and generate
`settings.php`, then imports the base database dump.

## Updating an existing installation

Before updating, copy the existing `config.sh`, `.admin_password.txt`, customized
`vhost-template.txt`, and optional `local_function.sh` to the external
`os2subsites_provision_config` directory. Back up these files before changing them;
keep the originals until the new loading arrangement has been verified.

In the external `config.sh`, remove any assignment to `SCRIPTDIR` or `CONFIGDIR`.
Replace `ADMINPASS=$(cat ...)` with `ADMINPASS_FILE="$CONFIGDIR/.admin_password.txt"`
and set `VHOSTTEMPLATE="$CONFIGDIR/vhost-template.txt"`. Update any local functions
that refer to deployment files through `SCRIPTDIR` to use `CONFIGDIR` instead.
Remove the old Composer hooks that copied configuration back into the package.
The scripts now require external configuration and do not fall back to files
inside the package; a missing file produces an error showing its expected path.

The module now lives in `bc_subsites/`. Repoint the existing module symlink to
that directory, keeping the module name `bc_subsites`, then run `drush cr`.
Do not uninstall the module; its entity type and database table are unchanged.

Remove the unused `DRUPAL` setting from your script configuration. Review
`local_function.sh` for calls to version-specific install or cron functions:
provisioning now uses `install_drupal()` and `set_crontab()` directly.

Remove the unused `subsites_config_dir`, `base_subsite_config_dir`,
`allowed_install_profiles`, and `default_profile` settings. Keep
`base_subsite_db_dump_path`; `base_database` is always the selected install option.
