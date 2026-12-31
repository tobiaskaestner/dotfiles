# direnv part of wsp: "use wsp" as the last line of the .envrc of a workspace.
#
# Loads the profile that WS_PROFILE names ("<workspace>:<profile>", set by wsp).
# direnv removes all of it again when the profile changes or the folder is left.
#
#   <workspace>/.wsp-hub/config            settings of the workspace
#   <workspace>/.wsp-hub/requirements.lock the packages of .venv
#   <workspace>/.wsp-hub/profiles/<profile>/
#      config            settings of the profile: checkout=<folder>, manifest=<folder> if west should use
#                        another one, or workon="<repository>...", see below
#      bin/              programs only for this profile (optional)
#      requirements.txt  Python packages on top of .venv (optional)
#
# Variants of a profile have its notes, settings and Python environment, but a worktree and folders of
# their own. wsp creates the worktree at the first use.
#   <profile>-review             for reviews
#   <profile>-demo-iteration-<n> the sources of a demo, builds go to <workspace>/demos/<profile>/iteration-<n>/apps
#
# A profile with workon= has a west workspace of its own, <workspace>/ws/<profile>: the repositories in
# workon= are worktrees, all others are copies that share their data with those in <workspace> (btrfs). There,
# checkout= is the main repository of the stream and manifest= the one whose west.yml is used. Its variants
# have such a workspace, too. wsp creates it at the first use.
# like=<profile>: starts where that one is, and uses its bin/ and requirements.txt if it has none of its own.

wsp_profile_dir() { echo "$1/.wsp-hub/profiles/$2"; } # <workspace> <stream>
wsp_stream() { # <workspace> <profile>: the profile that a variant belongs to
	if [[ ! -f $(wsp_profile_dir "$1" "$2")/config && $2 =~ ^(.+)-(review|demo-iteration-[0-9]+)$ ]]; then echo "${BASH_REMATCH[1]}"; else echo "$2"; fi
}
wsp_variant_checkout() { # <variant> <checkout of its stream>: beside the other worktrees of the repository
	case $2 in
	"$main" | "$worktrees"/*) echo "$worktrees/$1" ;;
	*/*) echo "${2%/*}/$1" ;;
	*) echo "$1" ;;
	esac
}

use_wsp() {
	local main='' worktrees='' stream workon='' space='' like='' env_of
	local ws=$PWD name=${PWD##*/} spaces='' p dir checkout='' manifest='' builds venv d
	local builds_root tmp_root ccache_base ccache_size
	. "${XDG_CONFIG_HOME:-$HOME/.config}/wsp/settings"
	export WSP_ROOT=$ws WSP_ACTIVE="$name:-"
	watch_file .wsp-hub/config

	# No profile, or one of another workspace
	[[ ${WS_PROFILE:-} == "$name:"* ]] || return 0
	p=${WS_PROFILE#*:}
	stream=$(wsp_stream "$ws" "$p")
	dir=$(wsp_profile_dir "$ws" "$stream")
	watch_file "$dir/config" "$dir/requirements.txt"
	if [[ ! -f $dir/config ]]; then
		log_error "wsp: no profile '$p' in $ws"
		return 1
	fi
	profile_env() { :; }
	[[ ! -f .wsp-hub/config ]] || . .wsp-hub/config
	. "$dir/config"
	if [[ -n $workon ]]; then
		space=$spaces/$p
		checkout=$space/$checkout
	elif [[ $stream != "$p" ]]; then
		checkout=$(wsp_variant_checkout "$p" "$checkout")
	fi
	if [[ -z $checkout || ! -d $ws/$checkout ]]; then
		log_error "wsp: profile '$p': no checkout '$checkout'"
		return 1
	fi
	manifest=${manifest:-${checkout#"$space/"}}
	export WSP_PROFILE=$p WSP_STREAM=$stream WSP_CHECKOUT=$ws/$checkout WSP_ACTIVE="$name:$p"
	export WSP_WORKSPACE=$ws${space:+/$space} WSP_WORKON=$workon

	# Builds
	if [[ -n ${WSP_NO_STICK:-} ]]; then
		builds=$ws/builds/local/$p
		WSP_ACTIVE+=" no-stick"
		mkdir -p "$builds"
	elif [[ $stream != "$p" && $p == "$stream"-demo-* ]]; then
		builds=$ws/demos/$stream/${p#"$stream"-demo-}/apps
		mkdir -p "$builds"
	else
		builds=$builds_root/$name/$p
		if mountpoint -q "$builds_root"; then
			mkdir -p "$builds"
		else
			log_error "wsp: the stick is not mounted, builds will fail. sudo systemctl start wrk.target"
		fi
	fi
	export WSP_BUILDS=$builds

	# Temporary files
	if mkdir -p "$tmp_root/$name/$p" 2>/dev/null; then
		export TMPDIR=$tmp_root/$name/$p
	else
		log_error "wsp: cannot create $tmp_root/$name/$p, temporary files go to /tmp"
	fi

	# west: the config of the workspace, with another manifest and default folders
	local cache=$ws/.cache/wsp/$p new conf
	mkdir -p "$cache"
	if [[ -n $space ]]; then conf=$ws/$space/.west/config; else conf=$cache/west.config; fi
	new=$(mktemp "$cache/west.XXXXXX")
	[[ ! -f .west/config ]] || cp .west/config "$new"
	git config -f "$new" manifest.path "$manifest"
	git config -f "$new" build.dir-fmt "$builds/{app}/{board}"
	git config -f "$new" alias.twister "twister --outdir $builds/twister"
	# west does not read the indented lines that git writes
	{ echo "# Written by wsp, changes are lost. Change .west/config instead."; sed 's/^[[:space:]]*//' "$new"; } > "$new.2"
	if cmp -s "$new.2" "$conf"; then rm "$new.2"; else mv "$new.2" "$conf"; fi
	rm -f "$new"
	export WEST_CONFIG_LOCAL=$conf

	# Compiler cache: builds in different folders share their objects
	export CCACHE_DIR=$ws/.cache/ccache CCACHE_MAXSIZE=$ccache_size
	export CCACHE_BASEDIR=$ccache_base CCACHE_NOHASHDIR=1

	# Python
	venv=$ws/.venv env_of=$stream
	[[ -z $like || -f $dir/requirements.txt ]] || env_of=$like
	if [[ -f $(wsp_profile_dir "$ws" "$env_of")/requirements.txt ]]; then
		if [[ -x $ws/.venvs/$env_of/bin/python ]]; then venv=$ws/.venvs/$env_of
		else log_error "wsp: the Python environment is missing, using .venv. Run: wsp venv $env_of"; fi
	fi
	export VIRTUAL_ENV=$venv
	PATH_add "$venv/bin"
	# A west that always works in the workspace of the profile
	[[ -z $space ]] || PATH_add "$(dirname "$(readlink -f "${XDG_CONFIG_HOME:-$HOME/.config}/wsp/settings")")/shims"

	[[ -z $like || -d $dir/bin ]] || dir=$(wsp_profile_dir "$ws" "$like")
	[[ ! -d $dir/bin ]] || PATH_add "$dir/bin"
	profile_env
}
