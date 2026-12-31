#!/bin/zsh
# One build of the headless harness, then the checks, at most six at a time.
# Each check has its own log in build/checks/. A check that runs longer than
# six minutes is stopped and counted as failed.
#
# Failure is a crash, an empty log, a non-zero exit, or that six-minute stop.
# The names are the harness words in Tools/Harness/main.swift. An unknown name
# is a failure and is not passed along: the harness treats an unknown word as
# a request to print the level, and then exits 0.
# `pace` is newer. When this harness has no such command, it is skipped.
emulate -L zsh
setopt no_unset no_notify no_check_jobs no_bg_nice

cd -- ${0:A:h}/..

typeset -a CHECKS
CHECKS=(
  bot
  tale
  guide
  check
  harbour
  ride
  skin
  day
  camera
  feel
  "fight kinds"
  "fight guardians"
  "fight boss"
  pace
  saves
  gates
  steps
)

if (( $# == 1 )) && [[ $1 == --list ]]; then
  print -l -- "${CHECKS[@]}"
  exit 0
fi

typeset -A is_check
local name
for name in "${CHECKS[@]}"; do
  is_check[$name]=1
done

typeset -a selected
if (( $# == 0 )); then
  selected=("${CHECKS[@]}")
else
  # A name with a space is one check. Quote it, or write the two words.
  typeset -a raw=("$@")
  integer k=1
  while (( k <= $#raw )); do
    if (( k < $#raw )) && [[ -n ${is_check[$raw[$k] $raw[$((k + 1))]]-} ]]; then
      selected+=("$raw[$k] $raw[$((k + 1))]")
      (( k += 2 ))
    else
      selected+=("$raw[$k]")
      (( k++ ))
    fi
  done
fi

mkdir -p -- build/checks

known() { [[ -n ${is_check[$1]-} ]]; }

# True when the harness source has a command of this one word.
harness_has() {
  [[ -f Tools/Harness/main.swift ]] && grep -q -e "case \"$1\"" Tools/Harness/main.swift
}

safe_name() {
  local s=$1
  s=${s// /-}
  s=${s//[^A-Za-z0-9_-]/-}
  [[ -n $s ]] || s=empty
  print -r -- $s
}

last_line() {
  local f=$1 text
  if [[ ! -s $f ]]; then
    print -r -- "(no output)"
    return
  fi
  text=$(<"$f")
  local -a lines
  lines=("${(@f)text}")
  while (( ${#lines} )) && [[ -z ${lines[-1]} ]]; do
    shift -p lines
  done
  if (( ${#lines} == 0 )); then
    print -r -- "(no output)"
  else
    print -r -- "${lines[-1]}"
  fi
}

# One check. Writes build/checks/<safe>.log and build/checks/<safe>.result.
run_one() {
  local name=$1 safe=$2
  local log="build/checks/${safe}.log"
  local result="build/checks/${safe}.result"
  local flag="build/checks/${safe}.timed"
  local -a args
  args=(${=name})
  : >"$log"
  rm -f -- "$flag"
  local start=$SECONDS hpid wpid rc
  build/harness "${args[@]}" >"$log" 2>&1 &
  hpid=$!
  {
    sleep 360
    print -r -- 1 >"$flag"
    kill -TERM $hpid 2>/dev/null
    sleep 2
    kill -KILL $hpid 2>/dev/null
  } &
  wpid=$!
  wait $hpid
  rc=$?
  if [[ -f $flag ]]; then
    rc=124
    print -r -- "stopped after 6 minutes" >>"$log"
  fi
  pkill -P $wpid 2>/dev/null
  kill -TERM $wpid 2>/dev/null
  wait $wpid 2>/dev/null
  rm -f -- "$flag"
  local seconds=$(( SECONDS - start ))
  print -r -- "$rc $seconds" >"$result"
  return 0
}

typeset -a to_run
local item safe
for item in "${selected[@]}"; do
  safe=$(safe_name "$item")
  if [[ $item == pace ]] && ! harness_has pace; then
    print -r -- "skipped: the harness has no pace check" >"build/checks/${safe}.log"
    print -r -- "skip 0" >"build/checks/${safe}.result"
  elif known "$item"; then
    to_run+=("$item")
  else
    print -r -- "unknown check" >"build/checks/${safe}.log"
    print -r -- "1 0" >"build/checks/${safe}.result"
  fi
done

if (( ${#to_run} )); then
  if ! zsh Tools/check.sh >build/checks/build.log 2>&1 || [[ ! -x build/harness ]]; then
    local note
    note=$(last_line build/checks/build.log)
    [[ -n $note && $note != "(no output)" ]] || note="harness did not build"
    local missed
    for missed in "${to_run[@]}"; do
      safe=$(safe_name "$missed")
      print -r -- "harness did not build" >"build/checks/${safe}.log"
      print -r -- "$note" >>"build/checks/${safe}.log"
      print -r -- "1 0" >"build/checks/${safe}.result"
    done
    to_run=()
  fi
fi

integer i=1
typeset -a batch pids
local b p
while (( i <= ${#to_run} )); do
  batch=()
  pids=()
  while (( i <= ${#to_run} && ${#batch} < 6 )); do
    batch+=("${to_run[$i]}")
    (( i++ ))
  done
  for b in "${batch[@]}"; do
    run_one "$b" "$(safe_name "$b")" &
    pids+=($!)
  done
  for p in "${pids[@]}"; do
    wait $p
  done
done

integer passed=0 failed=0 skipped=0
local sel result line rc seconds mark last
for sel in "${selected[@]}"; do
  safe=$(safe_name "$sel")
  result="build/checks/${safe}.result"
  if [[ ! -f $result ]]; then
    rc=1
    seconds=0
    last="(no result)"
  else
    line=$(<"$result")
    rc=${line%% *}
    seconds=${line#* }
    last=$(last_line "build/checks/${safe}.log")
  fi
  if [[ ! -s "build/checks/${safe}.log" ]]; then
    rc=1
    last="(no output)"
  fi
  if [[ -z ${rc:-} ]]; then
    rc=1
  fi
  if [[ $rc == skip ]]; then
    mark=skipped
    (( skipped++ ))
  elif (( rc == 0 )); then
    mark=passed
    (( passed++ ))
  else
    mark=FAILED
    (( failed++ ))
  fi
  print -r -- "$mark  ${seconds}s  $sel  $last"
done

print -r -- "total ${passed} passed, ${failed} failed, ${skipped} skipped, ${SECONDS}s"
if (( failed > 0 )); then
  exit 1
fi
exit 0
