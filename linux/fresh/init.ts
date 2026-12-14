// Hide the file explorer's unsaved-changes dot (the tab already shows unsaved state).
// Fresh draws it on a modified file and on every folder above it. There is no config option,
// so this clears the trailing badge of exactly those paths whenever buffers change.
const NO_DOT_NAMESPACE = "no-unsaved-dot";
let lastPaths = "";

registerHandler("refreshNoUnsavedDot", async function () {
  try {
    const paths = new Set<string>();
    for (const buffer of editor.listBuffers()) {
      if (!buffer.modified || !buffer.path) continue;
      let path = buffer.path;
      while (path.length > 1) {
        paths.add(path);
        const slash = path.lastIndexOf("/");
        if (slash <= 0) break;
        path = path.slice(0, slash);
      }
    }
    // Edits fire this per keystroke; only talk to the editor when the set of paths changes.
    const key = [...paths].sort().join("\n");
    if (key === lastPaths) return;
    lastPaths = key;

    editor.setFileExplorerSlots(
      NO_DOT_NAMESPACE,
      [...paths].map((path) => ({
        path,
        leading: null,
        suppressLeading: false,
        trailing: null,
        suppressTrailing: true,
        nameColor: null,
        suppressNameColor: false,
        priority: 1000,
      })),
    );
  } catch (err) {
    editor.debug(`no-unsaved-dot: ${err}`);
  }
});

for (const event of ["buffer_modified", "after_insert", "after_delete", "after_file_save", "after_file_open", "buffer_closed", "after_file_explorer_change"]) {
  editor.on(event, "refreshNoUnsavedDot");
}

// Open the diagnostics panel whenever the active file has an error (severity 1).
// Fresh has no setting for this, so the panel command is driven from the diagnostics hooks.
// - Opens once per file while its errors persist, so closing it by hand sticks until the file is clean again.
// - Gives focus back to the editor split, so typing is not interrupted.
// - Closes the panel again only if this script opened it and the active file has no errors left.
// - Caps the panel at DIAGNOSTICS_PANEL_MAX_ROWS rows (the plugin hardcodes 30% of the editor area,
//   which is huge with many errors). Applies to every panel, also one opened by hand, once per opening.
const AUTO_PANEL_ERROR = 1;
const DIAGNOSTICS_PANEL_MAX_ROWS = 10;
let lastCappedPanelBuffer = -1;
const autoOpenedFor = new Set<string>();
let autoPanelOpenedByUs = false;
let autoPanelBusy = false;

function diagnosticsPanelIsOpen(): boolean {
  return editor.listBuffers().some((b) => b.is_virtual && b.name.includes("Diagnostics"));
}

// Shrinks the diagnostics panel's split to at most DIAGNOSTICS_PANEL_MAX_ROWS rows, once per panel buffer.
// The panel plugin creates it big (about 70% of the area), so this runs as soon as the panel buffer is
// activated, on its own hook and without waiting, to keep the oversized frame as short as possible.
async function capDiagnosticsPanelHeight(): Promise<void> {
  const panel = editor.listBuffers().find((b) => b.is_virtual && b.name.includes("Diagnostics"));
  if (!panel || panel.id === lastCappedPanelBuffer) return;
  lastCappedPanelBuffer = panel.id;

  let splits = editor.listSplits();
  let panelSplit = splits.find((s) => s.bufferId === panel.id);
  if (!panelSplit) {
    await editor.flush();
    splits = editor.listSplits();
    panelSplit = splits.find((s) => s.bufferId === panel.id);
  }
  if (!panelSplit) {
    lastCappedPanelBuffer = -1;
    return;
  }
  if (panelSplit.height <= DIAGNOSTICS_PANEL_MAX_ROWS) return;

  // The pane directly above or below the panel, in the same column, shares its container.
  const sibling = splits.find(
    (s) =>
      s.splitId !== panelSplit.splitId &&
      s.x === panelSplit.x &&
      s.width === panelSplit.width &&
      Math.abs(s.y - panelSplit.y) <= Math.max(s.height, panelSplit.height) + 2,
  );
  if (!sibling) return;

  // setSplitRatio takes the fraction given to the container's FIRST child (clamped to 0.1-0.9).
  const total = panelSplit.height + sibling.height + 1;
  const panelFraction = DIAGNOSTICS_PANEL_MAX_ROWS / total;
  const panelIsFirst = panelSplit.y < sibling.y;
  editor.setSplitRatio(panelSplit.splitId, panelIsFirst ? panelFraction : 1 - panelFraction);
  editor.debug(`diagnostics-panel-cap: height ${panelSplit.height} -> ${DIAGNOSTICS_PANEL_MAX_ROWS} (max ${DIAGNOSTICS_PANEL_MAX_ROWS})`);
}

registerHandler("capDiagnosticsPanel", async function () {
  try {
    await capDiagnosticsPanelHeight();
  } catch (err) {
    editor.debug(`diagnostics-panel-cap: ${err}`);
  }
});

registerHandler("autoDiagnosticsPanel", async function () {
  if (autoPanelBusy) return;
  autoPanelBusy = true;
  try {
    const path = editor.getBufferPath(editor.getActiveBufferId());
    if (!path) return;
    const errors = editor
      .getAllDiagnostics()
      .filter((d) => d.severity === AUTO_PANEL_ERROR && editor.fileUriToPath(d.uri) === path).length;

    if (errors === 0) {
      autoOpenedFor.delete(path);
      if (autoPanelOpenedByUs && diagnosticsPanelIsOpen()) {
        await editor.runCommand("Toggle Diagnostics Panel");
      }
      autoPanelOpenedByUs = false;
      return;
    }

    if (autoOpenedFor.has(path) || diagnosticsPanelIsOpen()) return;
    autoOpenedFor.add(path);
    const editorSplit = editor.getActiveSplitId();
    await editor.runCommand("Show Diagnostics Panel");
    autoPanelOpenedByUs = true;
    await editor.delay(50);
    editor.focusSplit(editorSplit);
  } catch (err) {
    editor.debug(`auto-diagnostics-panel: ${err}`);
  } finally {
    autoPanelBusy = false;
  }
});

editor.on("diagnostics_updated", "autoDiagnosticsPanel");
editor.on("buffer_activated", "autoDiagnosticsPanel");
editor.on("buffer_activated", "capDiagnosticsPanel");

// Open the git diff review on request of the shell function `fdiff` (fresh/shell-hooks.zsh).
// The daemon does not see the environment of a new client, and `ready` fires only once per daemon.
// So `fdiff` writes a marker file and this timer picks it up, for a new and for a running daemon.
// - Marker: <XDG_RUNTIME_DIR or /tmp>/fresh-review/<session name>
// - Every daemon (for example the orchestrator) runs this timer. So the marker holds the session name, and only that daemon reads it.
// - Content: "<mode> <unix seconds>". Only the modes in REVIEW_MODES are accepted. A marker older than REVIEW_MARKER_MAX_AGE_S is ignored.
const REVIEW_MARKER_POLL_MS = 500;
const REVIEW_MARKER_MAX_AGE_S = 30;
const REVIEW_MODES: Record<string, string> = { worktree: "Review Diff" };
// The review opens in the unified layout. This plugin action (key "2" in the review) switches it to side-by-side.
const REVIEW_SIDE_BY_SIDE_ACTION = "review_layout_split";
// The files panel (staged and unstaged files on the left) starts hidden. This plugin action (key "F" in the review) shows it.
const REVIEW_FILES_PANEL_ACTION = "review_toggle_files_panel";
// The review plugin keeps the panel state between reviews, and `Review Diff` on an open review only refreshes it.
// So the action is a toggle that must run only when the panel is hidden. The plugin draws a hidden panel not at all,
// so the buffer "*files*" is empty while the panel is hidden and has text once it is shown.
const REVIEW_FILES_BUFFER = "*files*";
const REVIEW_PANEL_POLL_MS = 100;
const REVIEW_PANEL_POLL_TRIES = 30;
const REVIEW_PANEL_RENDER_MS = 400;
const SESSION_NAME_FLAG = "--session-name";
const PROC_SELF_CMDLINE = "/proc/self/cmdline";

// Session name of this daemon. The daemon has no FRESH_SESSION variable, so this reads its own command line.
// Returns null if the daemon has no name. Such a daemon never opens a review.
const readSessionName = function (): string | null {
  const args = (editor.readFile(PROC_SELF_CMDLINE) ?? "").split("\0");
  const index = args.indexOf(SESSION_NAME_FLAG);
  return index >= 0 && args[index + 1] ? args[index + 1] : null;
};

const reviewSessionName = readSessionName();

// Returns true if the files panel is hidden, false if shown, null if the review did not open.
const isReviewFilesPanelHidden = async function (): Promise<boolean | null> {
  for (let i = 0; i < REVIEW_PANEL_POLL_TRIES; i++) {
    if (editor.listBuffers().some((b) => b.is_virtual && b.name === REVIEW_FILES_BUFFER)) {
      // Give the plugin time to draw a panel that is shown.
      await editor.delay(REVIEW_PANEL_RENDER_MS);
      const files = editor.listBuffers().find((b) => b.is_virtual && b.name === REVIEW_FILES_BUFFER);
      return files === undefined ? null : files.length === 0;
    }
    await editor.delay(REVIEW_PANEL_POLL_MS);
  }
  return null;
};

registerHandler("pollReviewMarker", async function () {
  try {
    if (reviewSessionName === null) return;
    const dir = `${editor.getEnv("XDG_RUNTIME_DIR") || "/tmp"}/fresh-review`;
    const marker = `${dir}/${reviewSessionName}`;
    if (!editor.fileExists(marker)) return;
    const content = editor.readFile(marker) ?? "";
    // Delete first, so a slow command is never started twice.
    await editor.runOnTarget("rm", ["-f", marker], editor.getCwd());

    const [mode, seconds] = content.trim().split(/\s+/);
    const age = Date.now() / 1000 - Number(seconds);
    if (!(age >= -5 && age <= REVIEW_MARKER_MAX_AGE_S)) return;
    const command = REVIEW_MODES[mode];
    if (command === undefined) {
      editor.setStatus(`fdiff: unknown mode "${mode}"`);
      return;
    }
    await editor.runCommand(command);
    editor.executeAction(REVIEW_SIDE_BY_SIDE_ACTION);
    // Actions are queued, so read the panel state only after the layout switch is done.
    if ((await isReviewFilesPanelHidden()) === true) editor.executeAction(REVIEW_FILES_PANEL_ACTION);
  } catch (err) {
    editor.debug(`review-marker: ${err}`);
    editor.setStatus(`fdiff: ${err}`);
  }
});

editor.setInterval(REVIEW_MARKER_POLL_MS, "pollReviewMarker");

// Copy GitLab links of the active file, like the VS Code extension "Git Web Links".
// - "Copy GitLab Link to Selection": link to the selected lines on the current commit.
// - "Copy GitLab Link to Selection (Branch)": same link on the current branch name.
// - "Copy GitLab MR to Selection": URL of the open merge request of the current branch (or commit when HEAD is detached).
// The merge request lookup needs GITLAB_URL and GITLAB_TOKEN in the environment of Fresh.
const GITLAB_REMOTE = "origin";
const GITLAB_API_TIMEOUT_S = "10";
const GITLAB_STATUS_PREFIX = "GitLab";
const GITLAB_HTTP_OK = 200;
const GITLAB_DETACHED_HEAD = "HEAD";

// Runs git in a folder and returns the trimmed output. Throws with the git message when git fails.
const gitlabGit = async function (cwd: string, args: string[]): Promise<string> {
  const result = await editor.runOnTarget("git", args, cwd);
  if (result.code !== 0) throw new Error(`git ${args.join(" ")}: ${result.stderr.trim() || `exit code ${result.code}`}`);
  return result.stdout.trim();
};

// Splits a remote URL (https, ssh:// or scp-like) into the host and the project path without ".git".
const gitlabParseRemote = function (remote: string): { host: string; project: string } {
  const patterns = [
    /^https?:\/\/(?:[^@/]+@)?([^/]+)\/(.+?)(?:\.git)?\/?$/,
    /^ssh:\/\/(?:[^@/]+@)?([^/:]+)(?::\d+)?[:/](.+?)(?:\.git)?\/?$/,
    /^(?:[^@/]+@)?([^/:]+):(?!\/\/)(.+?)(?:\.git)?\/?$/,
  ];
  for (const pattern of patterns) {
    const match = pattern.exec(remote);
    if (match) return { host: match[1], project: match[2] };
  }
  throw new Error(`cannot read remote URL "${remote}"`);
};

// Returns the host of an http(s) URL such as GITLAB_URL.
const gitlabHostOf = function (url: string): string {
  const match = /^https?:\/\/(?:[^@/]+@)?([^/]+)/.exec(url);
  if (!match) throw new Error(`cannot read URL "${url}"`);
  return match[1];
};

// Encodes every path segment and keeps the slashes. Used for the file path and for branch names.
const gitlabEncodePath = function (path: string): string {
  return path.split("/").map(encodeURIComponent).join("/");
};

// Returns the 1-indexed line of a byte offset. A selection end at column 0 does not count as the next line.
const gitlabLineAt = async function (bufferId: number, position: number, isEnd: boolean): Promise<number> {
  const text = await editor.getBufferText(bufferId, 0, position);
  const line = text.split("\n").length;
  return isEnd && text.endsWith("\n") ? line - 1 : line;
};

// Collects the repository data of the active file: web base URL, project path, host, file path in the repository and the lines.
const gitlabContext = async function () {
  const bufferId = editor.getActiveBufferId();
  const file = editor.getBufferPath(bufferId);
  if (!file) throw new Error("the active buffer is not a file");
  const slash = file.lastIndexOf("/");
  const dir = file.slice(0, slash);

  // Fail with the git message when the file is outside a repository.
  const prefix = await gitlabGit(dir, ["rev-parse", "--show-prefix"]);
  const remote = await gitlabGit(dir, ["remote", "get-url", GITLAB_REMOTE]).catch(() => {
    throw new Error(`no remote "${GITLAB_REMOTE}"`);
  });
  const { host, project } = gitlabParseRemote(remote);

  const cursor = editor.getPrimaryCursor();
  if (cursor === null) throw new Error("no cursor");
  const start = Math.min(cursor.selection?.start ?? cursor.position, cursor.selection?.end ?? cursor.position);
  const end = Math.max(cursor.selection?.start ?? cursor.position, cursor.selection?.end ?? cursor.position);
  const startLine = await gitlabLineAt(bufferId, start, false);
  const endLine = end > start ? Math.max(startLine, await gitlabLineAt(bufferId, end, true)) : startLine;

  return { dir, host, project, base: `https://${host}/${project}`, filePath: prefix + file.slice(slash + 1), startLine, endLine };
};

// Builds the link to the selected lines and copies it.
const gitlabCopyLink = async function (useBranch: boolean): Promise<void> {
  const context = await gitlabContext();
  const ref = await gitlabGit(context.dir, useBranch ? ["rev-parse", "--abbrev-ref", "HEAD"] : ["rev-parse", "HEAD"]);
  if (useBranch && ref === GITLAB_DETACHED_HEAD) throw new Error("HEAD is detached, there is no branch");
  const lines = context.startLine === context.endLine ? `#L${context.startLine}` : `#L${context.startLine}-${context.endLine}`;
  const url = `${context.base}/-/blob/${gitlabEncodePath(ref)}/${gitlabEncodePath(context.filePath)}${lines}`;
  editor.copyToClipboard(url);
  editor.setStatus(`${GITLAB_STATUS_PREFIX}: Link copied (${useBranch ? "branch" : "commit"})`);
};

// Looks up the open merge request of the current branch and copies its URL.
const gitlabCopyMergeRequest = async function (): Promise<void> {
  const apiUrl = (editor.getEnv("GITLAB_URL") ?? "").replace(/\/+$/, "");
  const token = editor.getEnv("GITLAB_TOKEN") ?? "";
  if (token === "") throw new Error("GITLAB_TOKEN is not set");
  if (apiUrl === "") throw new Error("GITLAB_URL is not set");

  const context = await gitlabContext();
  // Never send the token to a host other than the one in GITLAB_URL.
  if (gitlabHostOf(apiUrl) !== context.host) {
    throw new Error(`remote host ${context.host} is not the host of GITLAB_URL`);
  }

  const branch = await gitlabGit(context.dir, ["rev-parse", "--abbrev-ref", "HEAD"]);
  const projectId = encodeURIComponent(context.project);
  const query =
    branch === GITLAB_DETACHED_HEAD
      ? `projects/${projectId}/repository/commits/${await gitlabGit(context.dir, ["rev-parse", "HEAD"])}/merge_requests`
      : `projects/${projectId}/merge_requests?state=opened&source_branch=${encodeURIComponent(branch)}`;

  // The last line of the output is the HTTP status code.
  const result = await editor.runOnTarget(
    "curl",
    ["-sS", "--max-time", GITLAB_API_TIMEOUT_S, "-w", "\n%{http_code}", "-H", `PRIVATE-TOKEN: ${token}`, `${apiUrl}/api/v4/${query}`],
    context.dir,
  );
  if (result.code !== 0) throw new Error(`curl failed: ${result.stderr.trim() || `exit code ${result.code}`}`);
  const split = result.stdout.lastIndexOf("\n");
  const status = Number(result.stdout.slice(split + 1));
  if (status !== GITLAB_HTTP_OK) throw new Error(`GitLab API answered HTTP ${status}`);

  const merged = JSON.parse(result.stdout.slice(0, split)) as { web_url: string; state: string }[];
  const openRequests = merged.filter((mr) => mr.state === "opened");
  if (openRequests.length === 0) throw new Error(`no open merge request for ${branch === GITLAB_DETACHED_HEAD ? "this commit" : `branch ${branch}`}`);
  editor.copyToClipboard(openRequests[0].web_url);
  editor.setStatus(`${GITLAB_STATUS_PREFIX}: Link copied (MR)`);
};

// Runs a command body and shows each error in the status bar.
const gitlabRun = async function (body: () => Promise<void>): Promise<void> {
  try {
    await body();
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    editor.setStatus(`${GITLAB_STATUS_PREFIX}: ${message}`);
    editor.debug(`gitlab-link: ${message}`);
  }
};

registerHandler("gitlabCopyLinkCommit", () => gitlabRun(() => gitlabCopyLink(false)));
registerHandler("gitlabCopyLinkBranch", () => gitlabRun(() => gitlabCopyLink(true)));
registerHandler("gitlabCopyMergeRequest", () => gitlabRun(gitlabCopyMergeRequest));

editor.registerCommand("Copy GitLab Link to Selection", "Copy the GitLab link to the selected lines (current commit)", "gitlabCopyLinkCommit", null);
editor.registerCommand("Copy GitLab Link to Selection (Branch)", "Copy the GitLab link to the selected lines (current branch)", "gitlabCopyLinkBranch", null);
editor.registerCommand("Copy GitLab MR to Selection", "Copy the URL of the open GitLab merge request of the current branch", "gitlabCopyMergeRequest", null);

// Select all occurrences of the current selection (like VS Code "Select All Occurrences").
// Fresh has only "add cursor at next match", so repeat it once for each other match.
registerHandler("selectAllOccurrences", async function () {
  const bufferId = editor.getActiveBufferId();
  let cursor = editor.getPrimaryCursor();
  if (cursor === null) return;
  if (cursor.selection === null || cursor.selection.start === cursor.selection.end) {
    // No selection: use the word at the cursor.
    editor.executeAction("select_word");
    await new Promise((resolve) => setTimeout(resolve, 50));
    cursor = editor.getPrimaryCursor();
    if (cursor === null || cursor.selection === null) return;
  }
  const text = await editor.getBufferText(bufferId);
  const needle = await editor.getBufferText(bufferId, cursor.selection.start, cursor.selection.end);
  if (needle.length === 0) return;
  let total = 0;
  for (let i = text.indexOf(needle); i !== -1; i = text.indexOf(needle, i + needle.length)) total++;
  const missing = total - editor.getAllCursors().length;
  if (missing > 0) editor.executeActions([{ action: "add_cursor_next_match", count: missing }]);
  editor.setStatus(`${total} occurrences selected`);
});

editor.registerCommand("Select All Occurrences", "Add a cursor at every match of the current selection", "selectAllOccurrences", null);

// Review diff: after "s", land on the next unstaged hunk, not on the staged hunk that was just moved.
// The review plugin keeps its state private, so this reads the panel text and finds the UNSTAGED section.
registerHandler("reviewStageNext", async function () {
  try {
    editor.executeAction("review_stage_scope");
    await editor.delay(700);
    const bufferId = editor.getActiveBufferId();
    const text = await editor.getBufferText(bufferId);
    const lines = text.split("\n");
    const section = lines.findIndex((line) => /^\s*\S?\s*UNSTAGED\b/.test(line));
    if (section < 0) return;
    const hunk = lines.findIndex((line, index) => index > section && /^\s*@@/.test(line));
    if (hunk < 0) return;
    const offset = editor.utf8ByteLength(lines.slice(0, hunk).join("\n") + "\n");
    editor.setBufferCursor(bufferId, offset);
  } catch (err) {
    editor.debug(`reviewStageNext: ${err}`);
  }
});

editor.registerCommand("Review Diff: Stage and Go to Next Unstaged", "Stage the hunk or file, then move to the next unstaged hunk", "reviewStageNext", null);
