# fish loads this file the first time uv is tab-completed, so it adds nothing to
# shell startup and always matches the installed uv version.
type -q uv; and uv generate-shell-completion fish | source
