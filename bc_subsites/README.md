# OS2Subsites management module for Drupal 10 and 11

Define the management site's settings in `settings.php` (or an included settings
file) using `$config['bc_subsites.settings']`.

| Setting | Purpose |
| --- | --- |
| `enabled` | Allow this installation to manage subsites. |
| `domain_suffix` | Shared domain suffix, without a leading dot. |
| `script_dir` | Absolute path to the provisioning scripts. |
| `base_subsite_db_dump_path` | Path to a compressed SQL dump for database-based installation. |

```php
$config['bc_subsites.settings'] = [
  'enabled' => TRUE,
  'domain_suffix' => 'example.com',
  'script_dir' => '/var/www/example/scripts/os2subsites_provision',
  'base_subsite_db_dump_path' => '/var/www/example/config/dumps/base.sql.gz',
];
```

Subsites are created only from `base_subsite_db_dump_path`. The create form
shows one preselected installation option: “Install from base database dump”.
The path is read from the management site's `settings.php` configuration.

On submission, a missing or unreadable dump produces a form error showing the
expected path and blocks creation. If no path is configured, the error explains
which setting to add. The provisioning script also checks the dump before
creating resources.

The dump must match the installed Drupal core, modules and site code.

Rebuild Drupal's cache after changing these settings. The provisioned site must
provide a `subsiteadmin` role for the administrator creation step.

Administrator setup reuses an account matching the supplied email address and
preserves its username while updating its password from `.admin_password.txt`.
If no account matches, it creates `subsiteadmin` using Drush. Both paths assign
the `subsiteadmin` role and send a one-time login email.
