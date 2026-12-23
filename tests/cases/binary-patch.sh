setup binary-patch
# An agent saves an image (a favicon, an OG card) but never commits it. run.sh promises "anything left uncommitted
# is saved and dropped", and `factory resume` promises "a dirty worktree is saved, then reset". The saved patch must
# bring the file back byte for byte, or the work is gone.
cat > "$T/stub/bin-agent.sh" <<'EOF'
#!/usr/bin/env bash
cat > /dev/null
printf 'PNG\000\001\002\377\376binary\000end' > src/logo.png
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[]}\n'
EOF
chmod +x "$T/stub/bin-agent.sh"
printf 'PNG\000\001\002\377\376binary\000end' > "$T/want.png"
item "Add a logo" feature
CLAUDE_BIN=$T/stub/bin-agent.sh run
p=$(item_dir)/uncommitted-1.patch
git clone -q "$R" "$T/c1"
check "uncommitted-1.patch restores the dropped image" \
  bash -c "[ -f '$p' ] && git -C '$T/c1' apply '$p' && cmp -s '$T/c1/src/logo.png' '$T/want.png'"

# A run killed hard leaves the worktree dirty; the next run pauses DIRTY_TREE and the owner resumes.
wt=$T/data/worktrees/t
printf 'PNG\000\001\002\377\376binary\000end' > "$wt/src/logo.png"
"$T/bin/factory" resume t > "$T/resume.log" 2>&1
rp=$(ls "$T"/data/runs/resume-*.patch 2>/dev/null | head -n1)
git clone -q "$R" "$T/c2"
check "factory resume saves the dirty worktree's image in its patch" \
  bash -c "[ -n '$rp' ] && git -C '$T/c2' apply '$rp' && cmp -s '$T/c2/src/logo.png' '$T/want.png'"
