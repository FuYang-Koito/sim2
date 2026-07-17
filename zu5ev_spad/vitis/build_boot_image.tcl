cd [file dirname [file normalize $argv0]]
setws [pwd]

if {$argc > 0 && [lindex $argv 0] == "release"} {
  set build_config "Release"
} else {
  set build_config "Debug"
}

exec make Config=${build_config} all