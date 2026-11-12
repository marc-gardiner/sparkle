# Ignite — secrets deny rules (text to paste)

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/context/ignite/ignite-flow.md` after the session logging note, on
every ignite run, greenfield and brownfield.

Ignite does not write `.claude/settings.json`. A plugin cannot ship permission rules
("Only `agent` and `subagentStatusLine` take effect", [plugins reference, settings](https://code.claude.com/docs/en/plugins-reference#settings)), and a session in auto mode may
refuse to write a settings file. Print the block below, in the final summary, as text the human
pastes in.

Skip the block, and say nothing, when `.claude/settings.json` already has `Read(./.env)` under
`permissions.deny` (look with the Grep tool). When the project has no `.env` file and no
`.env.*` file (Glob), still print it: the rule costs nothing and covers a file made later.

```
Keep Claude out of your secrets. Add this to .claude/settings.json (create the file if it is not
there; keep any "permissions" you already have and merge the lists):

{
  "permissions": {
    "deny": [
      "Read(./.env)",
      "Read(./.env.*)",
      "Read(./secrets/**)"
    ]
  }
}

Deny rules apply at once, with no trust prompt. They cover Claude's file tools and shell commands
such as cat, head, tail and sed that name the file. They do not stop a script that opens the file
itself. For that, turn on the sandbox.
```

Why this text, and where it comes from:

- The `Read(./.env)` and `Read(./.env.*)` pair is the example on Claude Code's settings page
  ([Edit a settings file](https://code.claude.com/docs/en/settings#edit-a-settings-file)). The `secrets/**` line is
  the same rule shape for a folder; drop it if the project has no such folder.
- "`deny` and `ask` rules apply right away" while `allow` rules wait for the folder to be trusted
  ([Settings, a committed key doesn't reach teammates](https://code.claude.com/docs/en/settings#a-committed-key-doesnt-reach-teammates)).
- What a Read deny covers, and what it does not: [Configure permissions, Read and Edit](https://code.claude.com/docs/en/permissions#read-and-edit). The page sends
  anyone who needs OS-level blocking to [the sandbox](https://code.claude.com/docs/en/sandboxing). On
  native Windows Claude Code runs commands unsandboxed, so the sandbox is the text's last
  sentence, not a step ignite takes.

In a non-interactive run, add the same block to the summary and write nothing.
