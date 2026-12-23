/// A sealed file was met without its key. Never a reason to replace, skip or
/// download the file again: it is fine, this process just cannot read it.
class LocalVaultLockedException implements Exception {
  const LocalVaultLockedException();
  @override
  String toString() => 'LocalVaultLockedException: no key for this file';
}

/// A sealed file that is cut short or altered. A [FormatException] like the
/// broken JSON or image it stands for, so it takes the same recovery.
class LocalVaultDamagedException extends FormatException {
  const LocalVaultDamagedException() : super('sealed file is damaged');
}
