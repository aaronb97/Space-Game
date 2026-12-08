# Repository navigation

See the [code map](docs/code-map.md) for app entry points, subsystem locations, and checks.

# Chat replies

For coding tasks, use the installed Caveman skill in lite mode for chat replies
unless I ask for normal mode.

After implementing a code change, include a draft commit message in your final
chat reply. Write the subject and body in Caveman lite. In the body, briefly
summarize the relevant chat context: what prompted the change and why the
chosen behavior fits. Put the subject, a blank line, and the body in one fenced
code block so the whole message can be copied in one action. Keep labels and
commentary outside the block.

# Swift style

- Write Swift code in the style produced by `swift-format`. After finishing Swift changes, run `swift-format format --recursive --in-place .` from the repository root and review the resulting diff.
- In new code, prefer a blank line between a completed control-flow block and the next statement. This applies to blocks such as `if`, `guard`, and loops. Use judgment where a blank line would interrupt a tightly related sequence.

# Save compatibility

Debug saves are disposable. Migration and backward compatibility are optional
for Debug saves.

# Verification

- Focus on code correctness. Avoid viewing the simulator or capturing or analyzing screenshots. Verify changes through code review and relevant build or test results.
