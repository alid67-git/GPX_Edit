/* Single source of truth for the web shell version.
 * Keep in sync with pubspec.yaml `version:` (the X.Y.Z before +build).
 * Run: python3 tool/sync_web_version.py
 */
var GPX_EDIT_APP_VERSION = '1.0.18';
if (typeof self !== 'undefined') {
  self.GPX_EDIT_APP_VERSION = GPX_EDIT_APP_VERSION;
}
if (typeof window !== 'undefined') {
  window.GPX_EDIT_APP_VERSION = GPX_EDIT_APP_VERSION;
}
