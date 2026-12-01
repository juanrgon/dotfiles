# fish loads this file the first time uvx is tab-completed, so it adds nothing to
# shell startup and always matches the installed uvx version.
type -q uvx; and uvx --generate-shell-completion fish | source
