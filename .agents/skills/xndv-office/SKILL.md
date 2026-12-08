---
name: xndv-office
description: Read, edit, convert or render OpenDocument/Office files (odt, fodt, ods, docx, md, pdf) in xndv, or co-edit a document the operator has open in LibreOffice Writer. Use when a task touches a document file or mentions LibreOffice, Writer, Track Changes, FODT or PDF output.
metadata:
  usage: |
    /xndv-office enable    set up this project: Nelson + .mcp.json + this skill (x-mcp-office)
    /xndv-office status    what works here: LibreOffice, odfdo, Nelson, the live server
    /xndv-office           documents in xndv: odt fodt ods docx md → pdf  (INSTALL_OFFICE)
      files    odfdo-<verb> --help · isolated soffice --headless --convert-to <fmt>
      live     MCP `nelson` at 127.0.0.1:8766 while Writer has the document open
---

# xndv-office

The xndv office family: LibreOffice (upstream, `/opt/libreoffice`), its bundled Python-UNO,
odfdo, and the Nelson MCP extension for live editing. Opt-in at build (`INSTALL_OFFICE=1`).

Probe first: `soffice --version` and `odfdo-flat --help`. If either fails, say so and stop.
Never install anything beyond what `enable` does.

## enable

Run `x-mcp-office` in the project root and report its output. It is idempotent:

1. installs Nelson in the operator's LibreOffice profile (refuses while LibreOffice runs — ask
   the operator to close it, then re-run);
2. adds the `nelson` server to `.mcp.json`;
3. links this skill into `.agents/skills/` (and `.claude/skills/`, created as a link to it).

Then tell the operator: restart the agent session so it loads `.mcp.json`, and open the
document in Writer (`lowriter <doc>`) for live editing. Whether to commit `.mcp.json` and the
skill links is the project's choice; the links are absolute, so they only resolve in xndv.

## status

Report one line each, without changing anything:

```sh
soffice --version                                   # LibreOffice
command -v odfdo-flat                               # odfdo
unopkg list 2>/dev/null | grep -i -A3 nelson        # Nelson, per user
jq -c '.mcpServers.nelson // empty' .mcp.json       # this project's entry
ss -ltn | grep -q 127.0.0.1:8766 && echo listening  # Writer open with Nelson
```

Name the missing piece and the move that fixes it (`/xndv-office enable`, open Writer, or
rebuild with `INSTALL_OFFICE=1`).

## Pick the path — never both on one document at once

| The document is… | Use |
|---|---|
| a file in the tree | `odfdo-*` CLIs, or isolated `soffice --headless` |
| open in the operator's Writer window | the `nelson` MCP server (`doc_list_open` first) |

**Before any file-level edit, check for LibreOffice's lock file** `.~lock.<name>#` beside the
document. If it exists, the document is open: use `nelson`, or ask the operator.

## Files

- `odfdo-<verb> --help` is the reference. Verbs: `diff flat folder from-csv from-json headers
  highlight markdown meta-print meta-update replace show styles table-shrink to-csv to-json
  userfield` (`ls ~/.local/bin/odfdo-*`).
- Python: `uv tool run --from odfdo python …`. Recipes:
  https://github.com/jdum/odfdo/tree/main/recipes
- Convert and render with an isolated profile and output dir, so the operator's profile (and
  the Nelson extension in it) is never loaded:

  ```sh
  soffice -env:UserInstallation=file://$(mktemp -d) --headless --convert-to pdf --outdir "$(mktemp -d)" doc.fodt
  ```

  Markdown: import `doc.md` as above with `--convert-to fodt`; export with
  `--convert-to md:Markdown`.
- UNO scripting runs on LibreOffice's bundled Python: `/opt/libreoffice/program/python`.
  Not the system, a venv or a uv Python.

## Live editing (MCP `nelson`)

Nelson runs **inside** LibreOffice: it listens on `127.0.0.1:8766` only while Writer is open
with the extension loaded. There is no server to start.

- **Not configured in this project?** Suggest `/xndv-office enable`.
- **Unreachable?** Writer isn't open (`lowriter <doc>`), or you are in another container. Tell
  the operator.
- Turn Track Changes on before editing. The operator reviews; never accept your own changes.
- Set Nelson's `writer.change_author` to your agent name before editing, so the operator can
  tell your changes from theirs.
- Don't save, close or export unless asked.
